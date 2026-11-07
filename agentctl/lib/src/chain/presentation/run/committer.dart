import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/run_env.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/agentctl_codegen.dart';
import 'package:agentctl/src/gates/domain/golden_images.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// The phase commit and the commit list the run reads its place from.
@LazySingleton(scope: 'run')
class Committer with RunAccess {
  Committer({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.git,
    required this.repo,
    required this.launcher,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final GitRepositoryInterface git;
  final Repo repo;
  final SandboxLauncher launcher;

  Future<void> refreshCommits() async {
    final base = await git.out(['merge-base', 'HEAD', baseRef]).orThrow();
    commits = await repo.commitsSince(base);
  }

  Future<String> chainBase() =>
      git.out(['merge-base', 'HEAD', baseRef]).orThrow();

  Future<String> commitPhase({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    await _agentctlCodegen();
    // Only snap renders goldens; a PNG changed any other way (a forced update
    // in test code, a hand edit) would slip past the human's review.
    if (trailers['Phase'] != 'snap') {
      final images = [
        for (final c in await repo.pending())
          if (isGoldenImage(c.path)) c.toString(),
      ];
      if (images.isNotEmpty) {
        throw Halt(
          trailers['Step'] ?? trailers['Phase'] ?? 'commit',
          'golden images changed outside the snap phase: '
          '${images.take(10).join(', ')}',
          step: trailers['Step'] ?? '',
        );
      }
    }
    final reason = overrideReason;
    final sha = await repo.commit(
      subject: subject,
      body: body,
      trailers: {...trailers, 'Override': ?reason},
      scope: scope,
    );
    overrideReason = null;
    InProgress.clear(paths.inProgress, files: ws.files);
    await refreshCommits();
    await repo.push(branch);
    return sha;
  }

  /// Regenerates agentctl's own generated files before the phase commit; a
  /// failure is logged and the next gate judges the tree (D11).
  Future<void> _agentctlCodegen() async {
    final pending = [for (final c in await repo.pending()) c.path];
    if (!wantsCodegen(ws, pending, selfHosting: selfHosting)) return;
    final r = await agentctlCodegen(
      ws,
      launcher,
      commonEnv(
        topic: topic,
        chain: chainNumber,
        worktree: ws.root,
        sdk: sdk,
        paths: paths,
        selfHosting: selfHosting,
      ),
    );
    if (!r.ok) {
      log('agentctl codegen failed (exit ${r.exitCode}): ${r.output.trim()}');
    }
  }
}
