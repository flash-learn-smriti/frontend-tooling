import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/commands/topic_publish_command.dart';
import 'package:agentctl/src/feature/presentation/publish_plan.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class PublishPlanCommand extends TopicPublishCommand {
  PublishPlanCommand({
    required super.workspaceOf,
    required super.configOf,
    required super.gitHubOf,
    required super.boardForOf,
    required super.trustedRootOf,
    required super.repoForOf,
    required super.clock,
    required this.configFiles,
  });

  final ConfigFiles configFiles;

  @override
  String get name => 'publish-plan';

  @override
  String get description => 'plan → chain sub-issues + draft feature PR';

  @override
  Future<GateResult> publish(Workspace ws, AgentctlConfig? config) =>
      publishPlan(
        ws,
        arg(0, 'topic'),
        gitHubOf(),
        say,
        board: boardFor(config),
        config: config,
        read: trustedRootOf().read,
        repoFor: repoForOf(),
        clock: clock,
        configFiles: configFiles,
      );
}
