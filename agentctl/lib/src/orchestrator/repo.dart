import '../commands/commit.dart' show trailer;
import '../git.dart';
import '../result.dart';
import '../workspace.dart';
import 'templates.dart';
import 'trailers.dart';

/// Stopped on purpose: the run can't continue without a human. [where] names
/// the unit of work, e.g. `01-03 green`.
class Halt implements Exception {
  Halt(this.where, this.reason, {this.details = '', this.step = ''});

  final String where;
  final String reason;
  final String details;

  /// The `Agent-Step` a human fix should carry.
  final String step;

  @override
  String toString() => 'halted at $where: $reason';
}

/// Paths a commit may never include, whatever the phase and `.gitignore`
/// say: the worktree's dummy env and its bake, gate reports and coverage
/// output.
bool neverStaged(String path) =>
    path.startsWith('.agent/') ||
    path.endsWith('lib/src/config/env/env.g.dart') ||
    RegExp(r'(^|/)env/\.env\.[a-z]+$').hasMatch(path) ||
    RegExp(r'(^|/)coverage/').hasMatch(path);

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
  Repo(this.ws) : git = Git(ws), templates = Templates(ws);

  final Workspace ws;
  final Git git;
  final Templates templates;

  Future<void> fetch() async => git.out(['fetch', '--prune', 'origin']);

  Future<bool> remoteBranchExists(String branch) async => (await ws.run('git', [
    'rev-parse',
    '--verify',
    '--quiet',
    'refs/remotes/origin/$branch',
  ])).ok;

  Future<bool> isAncestor(String a, String b) async =>
      (await ws.run('git', ['merge-base', '--is-ancestor', a, b])).ok;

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
    final r = await ws.run('git', [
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
    await ws.run('git', ['merge', '--abort']);
    return MergeOutcome.conflict;
  }

  /// Uncommitted changes minus paths that are never staged.
  Future<List<Change>> pending() async => [
    for (final c in await git.uncommitted())
      if (!neverStaged(c.path)) c,
  ];

  /// Commits what [scope] allows with `Agent-*` [trailers]; an empty commit
  /// when nothing changed, so the phase boundary is still recorded. Returns
  /// the new HEAD.
  Future<String> commit({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    final changes = [
      for (final c in await pending())
        if (scope.include == null || scope.include!(c)) c,
    ];
    final outside = [
      for (final c in changes)
        if (!scope.allowed(c.path)) c.toString(),
    ];
    if (outside.isNotEmpty) {
      throw Halt(
        trailers['Step'] ?? trailers['Phase'] ?? 'commit',
        'changes outside the allowed scope: ${outside.take(10).join(', ')}',
        step: trailers['Step'] ?? '',
      );
    }
    if (!scope.allowDeletes) {
      final deleted = [
        for (final c in changes)
          if (c.status == 'D') c.path,
      ];
      if (deleted.isNotEmpty) {
        throw Halt(
          trailers['Step'] ?? 'commit',
          'this phase may not delete files: ${deleted.join(', ')}',
          step: trailers['Step'] ?? '',
        );
      }
    }
    if (changes.isNotEmpty) {
      await git.out([
        'add',
        '--all',
        '--',
        ...{for (final c in changes) c.path},
      ]);
    }
    final message = Templates.fill(
      ws.read('tool/agentctl/templates/commit.md'),
      {
        'subject': subject,
        'body': body,
        'trailers': '${renderTrailers(trailers)}\n$trailer',
      },
    ).replaceAll('_none_\n\n', '');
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

  /// Pushes HEAD to [branch]; `--force-with-lease` after a rollback.
  /// A network failure is retried, then reported without stopping the run —
  /// the next push carries the commits.
  Future<bool> push(String branch, {bool force = false}) async {
    for (var i = 0; i < 3; i++) {
      final r = await ws.run('git', [
        'push',
        if (force) '--force-with-lease',
        '-u',
        'origin',
        'HEAD:refs/heads/$branch',
      ]);
      if (r.ok) return true;
      if (r.output.contains('rejected') || r.output.contains('stale info')) {
        throw GateError('push to $branch rejected: ${r.output}');
      }
      await Future<void>.delayed(Duration(seconds: 5 * (i + 1)));
    }
    return false;
  }
}
