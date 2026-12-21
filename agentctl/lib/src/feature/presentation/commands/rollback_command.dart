import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/feature/presentation/rollback.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class RollbackCommand extends GateCommand {
  RollbackCommand() {
    argParser.addFlag('yes', negatable: false);
  }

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
      host: GetIt.instance<HostEnvironment>(),
      files: ws.files,
    );
    final RunLock lock = RunLock.acquire(
      state.runLock,
      locks: GetIt.instance<LockStore>(),
      clock: GetIt.instance<Clock>(),
    );
    try {
      return await rollback(
        ws,
        arg(0, 'topic'),
        arg(1, 'step'),
        GetIt.instance<GitHubRepositoryInterface>(),
        say,
        yes: argResults!.flag('yes'),
        repoFor: GetIt.instance<RepoFor>(),
        state: state,
      );
    } finally {
      lock.release();
    }
  }
}
