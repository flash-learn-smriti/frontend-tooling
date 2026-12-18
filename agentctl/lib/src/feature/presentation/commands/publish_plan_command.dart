import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/feature/presentation/publish_plan.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class PublishPlanCommand extends GateCommand {
  @override
  String get name => 'publish-plan';

  @override
  String get description => 'plan → chain sub-issues + draft feature PR';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    await requireTools(ws);
    final AgentctlConfig? c = GetIt.instance<ConfigRepositoryInterface>()
        .board()
        .orThrow();
    return publishPlan(
      ws,
      arg(0, 'topic'),
      GetIt.instance<GitHubRepositoryInterface>(),
      say,
      board: c == null ? null : GetIt.instance<BoardFor>()(c.board),
      config: c,
      read: GetIt.instance<TrustedRoot>().read,
      repoFor: GetIt.instance<RepoFor>(),
      clock: GetIt.instance<Clock>(),
      configFiles: GetIt.instance<ConfigFiles>(),
    );
  }
}
