import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/feature/presentation/feature_finish.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class FeatureFinishCommand extends GateCommand {
  FeatureFinishCommand() {
    argParser.addFlag('yes', negatable: false);
  }

  @override
  String get name => 'feature-finish';

  @override
  String get description =>
      'close out a merged feature; --yes: skip the prompt';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    await requireTools(ws);
    final AgentctlConfig? c = GetIt.instance<ConfigRepositoryInterface>()
        .board()
        .orThrow();
    final String topic = arg(0, 'topic');
    final StatePaths state = StatePaths.forTopic(
      topic,
      host: GetIt.instance<HostEnvironment>(),
      files: ws.files,
    );
    final RunLock lock = RunLock.acquire(
      state.runLock,
      locks: GetIt.instance<LockStore>(),
      clock: GetIt.instance<Clock>(),
    );
    try {
      return await featureFinish(
        ws,
        topic,
        GetIt.instance<GitHubRepositoryInterface>(),
        say,
        yes: argResults!.flag('yes'),
        board: c == null ? null : GetIt.instance<BoardFor>()(c.board),
        repoFor: GetIt.instance<RepoFor>(),
        state: state,
      );
    } finally {
      lock.release();
    }
  }
}
