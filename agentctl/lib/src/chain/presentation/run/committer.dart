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
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — the committer is the only gate in front of every commit, so it needs the repository, git, workspace, paths and sandbox launcher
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
    final String base = await git.out(<String>[
      'merge-base',
      'HEAD',
      baseRef,
    ]).orThrow();
    commits = await repo.commitsSince(base);
  }

  Future<String> chainBase() =>
      git.out(<String>['merge-base', 'HEAD', baseRef]).orThrow();

  Future<String> commitPhase({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    await _agentctlCodegen();
    if (trailers['Phase'] != 'snap') {
      final List<String> images = <String>[
        for (final Change c in await repo.pending())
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
    final String? reason = overrideReason;
    final String sha = await repo.commit(
      subject: subject,
      body: body,
      trailers: <String, String>{...trailers, 'Override': ?reason},
      scope: scope,
    );
    overrideReason = null;
    InProgress.clear(paths.inProgress, files: ws.files);
    await refreshCommits();
    await repo.push(branch);
    return sha;
  }

  Future<void> _agentctlCodegen() async {
    final List<String> pending = <String>[
      for (final Change c in await repo.pending()) c.path,
    ];
    if (!wantsCodegen(ws, pending, selfHosting: selfHosting)) {
      return;
    }
    final ProcResult r = await agentctlCodegen(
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
