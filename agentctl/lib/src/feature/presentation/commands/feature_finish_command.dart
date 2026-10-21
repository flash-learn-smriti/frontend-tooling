import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/feature/presentation/feature_finish.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/orchestrator/locks.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `feature-finish`.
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
    final ws = workspace;
    await requireTools(ws);
    final c = GetIt.instance<ConfigRepositoryInterface>().board().orThrow();
    final lock = RunLock.acquire(StatePaths.forTopic(arg(0, 'topic')).runLock);
    try {
      return await featureFinish(
        ws,
        arg(0, 'topic'),
        GetIt.instance<GitHubRepositoryInterface>(),
        say,
        yes: argResults!.flag('yes'),
        board: c == null ? null : GetIt.instance<BoardFor>()(c.board),
        repoFor: GetIt.instance<RepoFor>(),
      );
    } finally {
      lock.release();
    }
  }
}
