import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart'
    show RepoForProvider;
import 'package:agentctl/src/feature/presentation/rollback.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class RollbackCommand extends GateCommand {
  RollbackCommand({
    required super.workspaceOf,
    required this.gitHubOf,
    required this.repoForOf,
    required this.host,
    required this.locks,
    required this.clock,
  }) {
    argParser.addFlag('yes', negatable: false);
  }

  final Provide<GitHubRepositoryInterface> gitHubOf;
  final RepoForProvider repoForOf;
  final HostEnvironment host;
  final LockStore locks;
  final Clock clock;

  @override
  String get name => 'rollback';

  @override
  String get description =>
      'reset a step and the steps after it; --yes: skip the prompt';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    await requireTools(ws);
    final StatePaths state = StatePaths.forTopic(
      arg(0, 'topic'),
      host: host,
      files: ws.files,
    );
    final RunLock lock = RunLock.acquire(
      state.runLock,
      locks: locks,
      clock: clock,
    );
    try {
      return await rollback(
        ws,
        arg(0, 'topic'),
        arg(1, 'step'),
        gitHubOf(),
        say,
        yes: argResults!.flag('yes'),
        repoFor: repoForOf(),
        state: state,
      );
    } finally {
      lock.release();
    }
  }
}
