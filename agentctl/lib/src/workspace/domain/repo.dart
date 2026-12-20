import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/core/dart_source.dart' show isGenerated;
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/secrets.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart'
    show isProtectedPath, protectedPaths;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

export 'entities/git_entities.dart' show MergeOutcome;

part 'repo_halt.dart';
part 'repo_scope.dart';

bool neverStaged(String path) =>
    path.startsWith('.agent/') ||
    path.endsWith('lib/src/config/env/env.g.dart') ||
    RegExp(r'(^|/)env/\.env\.[a-z]+$').hasMatch(path) ||
    RegExp('(^|/)tls/').hasMatch(path) ||
    RegExp('(^|/)coverage/').hasMatch(path);

String? gitDirOf(String root, {required FileStore files}) {
  final String dotGit = p.join(root, '.git');
  final String dir;
  switch (files.type(dotGit, followLinks: false)) {
    case EntryType.directory:
      dir = dotGit;
    case EntryType.file:
      final RegExpMatch? m = RegExp(
        r'^gitdir:\s*(.+?)\s*$',
        multiLine: true,
      ).firstMatch(files.read(dotGit).orThrow());
      if (m == null) {
        return null;
      }
      dir = p.normalize(p.join(root, m[1]));
    case EntryType.link:
    case EntryType.notFound:
      return null;
  }
  return files.exists(dir) ? files.resolveLinks(dir).orThrow() : null;
}

class Repo {
  Repo(
    this.ws, {
    required GitRepositoryInterface git,
    required this.environment,
    this.secrets,
    this.log,
    this.record,
    String Function(String rel)? read,
  }) : gitRepository = git,
       templates = Templates(ws, read: read);

  final Workspace ws;
  final GitRepositoryInterface gitRepository;
  final Templates templates;
  final void Function(String line)? log;
  final void Function(LedgerRow row)? record;
  final Map<String, String> environment;

  SecretSet? secrets;

  Future<void> fetch() => gitRepository.fetch().orThrow();

  Future<bool> remoteBranchExists(String branch) =>
      gitRepository.remoteBranchExists(branch).orThrow();

  Future<bool> isAncestor(String a, String b) =>
      gitRepository.isAncestor(a, b).orThrow();

  Future<List<TrailerCommit>> commitsSince(String base) =>
      gitRepository.commitsSince(base).orThrow();

  Future<MergeOutcome> merge(String ref, {required String message}) =>
      gitRepository.merge(ref, message: message).orThrow();

  Future<List<String>> protectedChanges({bool selfHosting = false}) async {
    final ProcResult r = await ws.git(<String>[
      'status',
      '--porcelain=v1',
      '-z',
      '-uall',
      '--',
      ...protectedPaths,
    ]);
    if (!r.ok) {
      throw GateError('git status failed: ${r.stderr}');
    }
    final List<String> entries = r.stdout.split('\x00');
    final List<String> changed = <String>[];
    for (int i = 0; i < entries.length; i++) {
      final String e = entries[i];
      if (e.length < 4) {
        continue;
      }
      final bool moved = e[0] == 'R' || e[0] == 'C';
      final String? from = moved && i + 1 < entries.length
          ? entries[i + 1]
          : null;
      if (moved) {
        i++;
      }
      if (isProtectedPath(e.substring(3), selfHosting: selfHosting) ||
          (from != null && isProtectedPath(from, selfHosting: selfHosting))) {
        changed.add(e.trim());
      }
    }
    if (ws.gitDir != null && gitDirOf(ws.root, files: ws.files) != ws.gitDir) {
      changed.add('.git');
    }
    return changed;
  }

  Future<List<Change>> pending() async => <Change>[
    for (final Change c in await gitRepository.uncommitted().orThrow())
      if (!neverStaged(c.path)) c,
  ];

  static final RegExp _pluginRegistrant = RegExp(
    r'(^|/)(GeneratedPluginRegistrant\.\w+|generated_plugin(s|_registrant)\.\w+)$',
  );

  static bool _revertable(String path) =>
      isGenerated(path) ||
      _pluginRegistrant.hasMatch(path) ||
      path.startsWith('${HostProfile.current.vaultDir}/bases/') ||
      path.startsWith('${HostProfile.current.vaultDir}/.obsidian/') ||
      RegExp('(^|/)coverage/').hasMatch(path);

  Future<Set<String>> _drift(List<Change> changes, CommitScope scope) async {
    final List<String> candidates = <String>[
      for (final Change c in changes)
        if (!scope.allowed(c.path) && _revertable(c.path)) c.path,
    ];
    if (candidates.isEmpty) {
      return const <String>{};
    }
    final Set<String> untracked = <String>{
      for (final Change c in await gitRepository.untracked().orThrow()) c.path,
    };
    return <String>{
      for (final String path in candidates)
        if (!untracked.contains(path)) path,
    };
  }

  Future<void> _revertDrift(Set<String> drift) async {
    await gitRepository.out(<String>['checkout', '--', ...drift]).orThrow();
    for (final String path in drift) {
      log?.call('  restored $path: out of scope, drift from a tool');
    }
    record?.call(LedgerRow.reverted(paths: drift.toList()));
  }

  Future<String> commit({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    List<Change> changes = <Change>[
      for (final Change c in await pending())
        if (scope.include == null || scope.include!(c)) c,
    ];
    final Set<String> drift = await _drift(changes, scope);
    final List<String> outside = <String>[
      for (final Change c in changes)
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
      changes = <Change>[
        for (final Change c in changes)
          if (!drift.contains(c.path)) c,
      ];
    }
    if (!scope.allowDeletes) {
      final List<String> deleted = <String>[
        for (final Change c in changes)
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
      await gitRepository.out(<String>[
        'add',
        '--all',
        '--',
        ...<String>{for (final Change c in changes) c.path},
      ]).orThrow();
    }
    final String message = Templates.fill(
      templates.source('commit'),
      <String, String>{
        'subject': subject,
        'body': body,
        'trailers': '${renderTrailers(trailers)}\n$trailer',
      },
    ).replaceAll('_none_\n\n', '');
    await gitRepository.out(<String>[
      'commit',
      '--no-verify',
      if (changes.isEmpty) '--allow-empty',
      '--cleanup=strip',
      '-m',
      message,
    ]).orThrow();
    return gitRepository.head().orThrow();
  }

  static String _unitOf(Map<String, String> trailers) {
    for (final String key in <String>['Step', 'Phase']) {
      final String? v = trailers[key];
      if (v != null && v.isNotEmpty) {
        return v;
      }
    }
    return 'commit';
  }

  Future<void> _haltOnSecrets(
    List<Change> changes,
    String message,
    Map<String, String> trailers,
  ) async {
    final SecretSet set = secrets =
        (secrets ?? SecretSet.load(ws, environment: environment)).refreshed();
    if (set.isEmpty) {
      return;
    }
    final List<String> hits = <String>[];
    final List<String> inMessage = set.find(message);
    if (inMessage.isNotEmpty) {
      hits.add('commit message: ${inMessage.join(', ')}');
    }
    final Set<String> untracked = <String>{
      for (final Change c in await gitRepository.untracked().orThrow()) c.path,
    };
    for (final Change c in changes) {
      if (c.status == 'D') {
        continue;
      }
      final List<String> names = set.find(await _addedText(c.path, untracked));
      if (names.isNotEmpty) {
        hits.add('${c.path}: ${names.join(', ')}');
      }
    }
    if (hits.isEmpty) {
      return;
    }
    final String step = trailers['Step'] ?? '';
    throw Halt(
      _unitOf(trailers),
      'a secret value appears in the changes',
      details: hits.join('\n'),
      step: step,
    );
  }

  Future<String> _addedText(String path, Set<String> untracked) async {
    final String abs = ws.abs(path);
    String whole() => ws.files.type(abs) == EntryType.file
        ? utf8.decode(ws.files.readBytes(abs).orThrow(), allowMalformed: true)
        : '';
    if (untracked.contains(path)) {
      return whole();
    }
    final ProcResult r = await ws.git(<String>[
      'diff',
      'HEAD',
      '--no-renames',
      '--no-color',
      '-U0',
      '--',
      ':(literal)$path',
    ]);
    if (!r.ok) {
      throw GateError('git diff failed: ${r.stderr}');
    }
    if (RegExp(
      r'^Binary files .* differ$',
      multiLine: true,
    ).hasMatch(r.stdout)) {
      return whole();
    }
    return <String>[
      for (final String line in const LineSplitter().convert(r.stdout))
        if (line.startsWith('+') && !line.startsWith('+++ ')) line.substring(1),
    ].join('\n');
  }

  Future<void> push(String branch, {bool force = false}) =>
      gitRepository.push(branch, force: force).orThrow();
}
