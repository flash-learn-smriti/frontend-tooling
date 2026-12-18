import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/di/chain_run_root.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class FeatureRunCommand extends AgentctlCommand {
  FeatureRunCommand() {
    argParser.addFlag('retry', negatable: false);
  }

  @override
  String get name => 'feature-run';

  @override
  String get description =>
      "run every chain that isn't ready or merged, in order";

  @override
  Future<int> run() async {
    final Workspace ws = GetIt.instance<Workspace>();
    final String topic = arg(0, 'topic');
    final AgentctlConfig? c = GetIt.instance<ConfigRepositoryInterface>()
        .board()
        .orThrow();
    return await featureRun(
      ws,
      topic,
      gh: GetIt.instance<GitHubRepositoryInterface>(),
      board: c == null ? null : GetIt.instance<BoardFor>()(c.board),
      say: say,
      runChain: (int n) => runChainCommand(
        ws,
        topic,
        n,
        retry: argResults!.flag('retry'),
        host: GetIt.instance<HostEnvironment>(),
      ),
    );
  }
}
