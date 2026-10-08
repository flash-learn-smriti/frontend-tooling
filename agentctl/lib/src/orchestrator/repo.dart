import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../dart_source.dart' show isGenerated;
import '../git.dart';
import '../protected_paths.dart' show isProtectedPath, protectedPaths;
import '../result.dart';
import '../workspace.dart';
import 'retry.dart';
import 'secrets.dart';
import 'templates.dart';
import 'trailers.dart';

/// Stopped on purpose: the run can't continue without a human. [where] names
/// the unit of work, e.g. `01-03 green`.
class Halt implements Exception {
  Halt(
    this.where,
    this.reason, {
    this.details = '',
    this.step = '',
    this.infra = false,
    this.exhausted = false,
    this.overridable = false,
    this.deferrable = false,
  });

  final String where;
  final String reason;
  final String details;

  /// The network, GitHub or the orchestrator failed, not the work: a re-run
  /// unchanged is right, and no human fix is due.
  final bool infra;

  /// A unit's whole ladder failed on this tree: a retry starts at its last rung.
  final bool exhausted;

  /// A gate's verdict ended the unit, so a human may replace it
  /// (`GateOverride`). Commit scope, protected paths and secrets are not
  /// verdicts.
  final bool overridable;

  /// The ladder gave up on a review fix, not a guard of the run: a finding
  /// may be left to the human reviewer instead of stopping the chain. Never
  /// set for a protected path, a secret, a golden, the infrastructure or a
  /// token budget.
  final bool deferrable;

  /// The `Agent-Step` a human fix should carry.
  final String step;

  @override
  String toString() => 'halted at $where: $reason';
}

/// Paths a commit may never include, whatever the phase and `.gitignore`
/// say: the worktree's env and its bake, the TLS certificate, gate reports
/// and coverage output.
bool neverStaged(String path) =>
    path.startsWith('.agent/') ||
    path.endsWith('lib/src/config/env/env.g.dart') ||
    RegExp(r'(^|/)env/\.env\.[a-z]+$').hasMatch(path) ||
    RegExp(r'(^|/)tls/').hasMatch(path) ||
    RegExp(r'(^|/)coverage/').hasMatch(path);

/// The git dir `<root>/.git` leads to, symlinks resolved: the directory
/// itself, or a `.git` file's `gitdir:` target. Null when there is none.
String? gitDirOf(String root) {
  final dotGit = p.join(root, '.git');
  final String dir;
  switch (FileSystemEntity.typeSync(dotGit, followLinks: false)) {
    case FileSystemEntityType.directory:
      dir = dotGit;
    case FileSystemEntityType.file:
      final m = RegExp(
        r'^gitdir:\s*(.+?)\s*$',
        multiLine: true,
      ).firstMatch(File(dotGit).readAsStringSync());
      if (m == null) return null;
      dir = p.normalize(p.join(root, m[1]!));
    default:
      return null;
  }
  return Directory(dir).existsSync()
      ? Directory(dir).resolveSymbolicLinksSync()
      : null;
}

enum MergeOutcome { upToDate, merged, conflict }

/// What one phase commit may contain.
class CommitScope {
  const CommitScope({
    required this.allowed,
    this.include,
    this.allowDeletes = true,
  });

  /// A changed path outside this halts the run.
  final bool Function(String path) allowed;

  /// Only matching changes are staged; the rest stay in the tree.
  final bool Function(Change change)? include;
  final bool allowDeletes;
}

/// The orchestrator's git writes. They run outside the sandbox, so they only
/// ever stage paths a scope allows.
class Repo {
  /// [fetch] and [push] retry an outage under [retry] (30 minutes, real
  /// sleeps, unless given). [log] and [record] get a line and a ledger record
  /// for every file [commit] restores. Templates, `commit.md` included, are
  /// read through [read] when given.
  Repo(
    this.ws, {
    this.secrets,
    InfraRetry? retry,
    this.log,
    this.record,
    String Function(String rel)? read,
  }) : git = Git(ws),
       templates = Templates(ws, read: read),
       _retry = retry ?? InfraRetry();

  final Workspace ws;
  final Git git;
  final Templates templates;
  final InfraRetry _retry;
  final void Function(String line)? log;
  final void Function(Map<String, Object?> record)? record;

  /// Loaded on the first commit unless given; reloaded when `.env.dev` changes.
  SecretSet? secrets;

  Future<void> fetch() => _retry.run('git fetch', () async {
    final r = await ws.git(['fetch', '--prune', 'origin']);
    if (r.ok) return;
    throw GateError(
      'git fetch --prune origin failed: ${r.stderr}',
      transient: transientText(r.output),
    );
  });

  Future<bool> remoteBranchExists(String branch) async => (await ws.git([
    'rev-parse',
    '--verify',
    '--quiet',
    'refs/remotes/origin/$branch',
  ])).ok;

  Future<bool> isAncestor(String a, String b) async =>
      (await ws.git(['merge-base', '--is-ancestor', a, b])).ok;

  /// Commits on HEAD that aren't on [base], oldest first.
  Future<List<TrailerCommit>> commitsSince(String base) async => parseLog(
    await git.out([
      'log',
      '--reverse',
      '--format=%H%x1f%s%x1f%B%x1e',
      '$base..HEAD',
    ]),
  );

  /// Merges [ref] into HEAD with a merge commit. A conflict is aborted, so the
  /// tree is left as it was.
  Future<MergeOutcome> merge(String ref, {required String message}) async {
    final r = await ws.git([
      'merge',
      '--no-ff',
      '--no-edit',
      '-m',
      message,
      ref,
    ]);
    if (r.ok) {
      return r.stdout.contains('Already up to date')
          ? MergeOutcome.upToDate
          : MergeOutcome.merged;
    }
    await ws.git(['merge', '--abort']);
    return MergeOutcome.conflict;
  }

  /// Protected paths ([protectedPaths]) that differ from HEAD, as `XY path`
  /// lines, plus `.git` once it no longer leads to the pinned git dir. Gates
  /// and agents can't write them, so any entry is an escape attempt or a
  /// human's edit; either way a human must look before anything runs. With
  /// [selfHosting] a change inside `tool/agentctl` is not one (see
  /// [isProtectedPath]).
  Future<List<String>> protectedChanges({bool selfHosting = false}) async {
    final r = await ws.git([
      'status',
      '--porcelain=v1',
      '-z',
      '-uall',
      '--',
      ...protectedPaths,
    ]);
    if (!r.ok) throw GateError('git status failed: ${r.stderr}');
    final entries = r.stdout.split('\x00');
    final changed = <String>[];
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      if (e.length < 4) continue;
      final moved = e[0] == 'R' || e[0] == 'C';
      final from = moved && i + 1 < entries.length ? entries[i + 1] : null;
      if (moved) i++;
      if (isProtectedPath(e.substring(3), selfHosting: selfHosting) ||
          (from != null && isProtectedPath(from, selfHosting: selfHosting))) {
        changed.add(e.trim());
      }
    }
    if (ws.gitDir != null && gitDirOf(ws.root) != ws.gitDir) {
      changed.add('.git');
    }
    return changed;
  }

  /// Uncommitted changes minus paths that are never staged.
  Future<List<Change>> pending() async => [
    for (final c in await git.uncommitted())
      if (!neverStaged(c.path)) c,
  ];

  /// What `flutter pub get` rewrites per platform when a plugin is added.
  static final _pluginRegistrant = RegExp(
    r'(^|/)(GeneratedPluginRegistrant\.\w+|generated_plugin(s|_registrant)\.\w+)$',
  );

  /// Out-of-scope drift a tool leaves behind and a human would only discard:
  /// generated files, plugin registrants, the docs vault's bases and settings,
  /// coverage output.
  static bool _revertable(String path) =>
      isGenerated(path) ||
      _pluginRegistrant.hasMatch(path) ||
      path.startsWith('docs/bases/') ||
      path.startsWith('docs/.obsidian/') ||
      RegExp(r'(^|/)coverage/').hasMatch(path);

  /// The paths of [changes] that [_revertDrift] restores: tracked,
  /// out of scope and revertable. An untracked file stays for the scope
  /// check: deleting files is not this function's job.
  Future<Set<String>> _drift(List<Change> changes, CommitScope scope) async {
    final candidates = [
      for (final c in changes)
        if (!scope.allowed(c.path) && _revertable(c.path)) c.path,
    ];
    if (candidates.isEmpty) return const {};
    final untracked = {for (final c in await git.untracked()) c.path};
    return {
      for (final path in candidates)
        if (!untracked.contains(path)) path,
    };
  }

  Future<void> _revertDrift(Set<String> drift) async {
    await git.out(['checkout', '--', ...drift]);
    for (final path in drift) {
      log?.call('  restored $path: out of scope, drift from a tool');
    }
    record?.call({'kind': 'reverted', 'paths': drift.toList()});
  }

  /// Commits what [scope] allows with `Agent-*` [trailers]; an empty commit
  /// when nothing changed, so the phase boundary is still recorded. Returns
  /// the new HEAD.
  Future<String> commit({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    var changes = [
      for (final c in await pending())
        if (scope.include == null || scope.include!(c)) c,
    ];
    final drift = await _drift(changes, scope);
    final outside = [
      for (final c in changes)
        if (!scope.allowed(c.path) && !drift.contains(c.path)) c.toString(),
    ];
    if (outside.isNotEmpty) {
      throw Halt(
        _unitOf(trailers),
        'changes outside the allowed scope: ${outside.take(10).join(', ')}',
        step: trailers['Step'] ?? '',
      );
    }
    if (drift.isNotEmpty) {
      await _revertDrift(drift);
      changes = [
        for (final c in changes)
          if (!drift.contains(c.path)) c,
      ];
    }
    if (!scope.allowDeletes) {
      final deleted = [
        for (final c in changes)
          if (c.status == 'D') c.path,
      ];
      if (deleted.isNotEmpty) {
        throw Halt(
          _unitOf(trailers),
          'this phase may not delete files: ${deleted.join(', ')}',
          step: trailers['Step'] ?? '',
        );
      }
    }
    await _haltOnSecrets(changes, '$subject\n$body', trailers);
    if (changes.isNotEmpty) {
      await git.out([
        'add',
        '--all',
        '--',
        ...{for (final c in changes) c.path},
      ]);
    }
    final message = Templates.fill(templates.source('commit'), {
      'subject': subject,
      'body': body,
      'trailers': '${renderTrailers(trailers)}\n$trailer',
    }).replaceAll('_none_\n\n', '');
    await git.out([
      'commit',
      '--no-verify',
      if (changes.isEmpty) '--allow-empty',
      '--cleanup=strip',
      '-m',
      message,
    ]);
    return git.head();
  }

  /// What a halt about a commit names: the step, else the phase (a chain gate
  /// or review commit has no step, and the trailer is empty, not absent).
  static String _unitOf(Map<String, String> trailers) {
    for (final key in ['Step', 'Phase']) {
      final v = trailers[key];
      if (v != null && v.isNotEmpty) return v;
    }
    return 'commit';
  }

  /// Halts when the lines [changes] add, or the commit [message], contain a
  /// dev secret value ([SecretSet]). The agent put it there on purpose or by
  /// a serious mistake, so a human looks instead of it being redacted. The
  /// halt names files and keys, never the value.
  Future<void> _haltOnSecrets(
    List<Change> changes,
    String message,
    Map<String, String> trailers,
  ) async {
    final set = secrets = (secrets ?? SecretSet.load(ws)).refreshed();
    if (set.isEmpty) return;
    final hits = <String>[];
    final inMessage = set.find(message);
    if (inMessage.isNotEmpty) {
      hits.add('commit message: ${inMessage.join(', ')}');
    }
    final untracked = {for (final c in await git.untracked()) c.path};
    for (final c in changes) {
      if (c.status == 'D') continue;
      final names = set.find(await _addedText(c.path, untracked));
      if (names.isNotEmpty) hits.add('${c.path}: ${names.join(', ')}');
    }
    if (hits.isEmpty) return;
    final step = trailers['Step'] ?? '';
    throw Halt(
      _unitOf(trailers),
      'a secret value appears in the changes',
      details: hits.join('\n'),
      step: step,
    );
  }

  /// What a commit adds to [path]: the added diff lines, or the whole file
  /// when it is new or binary. Links are not followed: git stores the target.
  Future<String> _addedText(String path, Set<String> untracked) async {
    final file = File(ws.abs(path));
    String whole() => FileSystemEntity.isFileSync(file.path)
        ? utf8.decode(file.readAsBytesSync(), allowMalformed: true)
        : '';
    if (untracked.contains(path)) return whole();
    final r = await ws.git([
      'diff',
      'HEAD',
      '--no-renames',
      '--no-color',
      '-U0',
      '--',
      ':(literal)$path',
    ]);
    if (!r.ok) throw GateError('git diff failed: ${r.stderr}');
    if (RegExp(
      r'^Binary files .* differ$',
      multiLine: true,
    ).hasMatch(r.stdout)) {
      return whole();
    }
    return [
      for (final line in const LineSplitter().convert(r.stdout))
        if (line.startsWith('+') && !line.startsWith('+++ ')) line.substring(1),
    ].join('\n');
  }

  /// Pushes HEAD to [branch]; `--force-with-lease` after a rollback. An
  /// outage is retried under the budget, then [InfraFailure]; a rejected push
  /// or a refused credential throws at once, for a human.
  Future<void> push(String branch, {bool force = false}) =>
      _retry.run('git push $branch', () async {
        final r = await ws.git([
          'push',
          if (force) '--force-with-lease',
          '-u',
          'origin',
          'HEAD:refs/heads/$branch',
        ]);
        if (r.ok) return;
        if (r.output.contains('rejected') || r.output.contains('stale info')) {
          throw GateError('push to $branch rejected: ${r.output}');
        }
        throw GateError(
          'git push to $branch failed: ${r.output}',
          transient: transientText(r.output),
        );
      });
}
