import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/feature/presentation/commands/topic_publish_command.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class GhSyncCommand extends TopicPublishCommand {
  GhSyncCommand({
    required super.workspaceOf,
    required super.configOf,
    required super.gitHubOf,
    required super.boardForOf,
    required super.trustedRootOf,
    required super.repoForOf,
    required super.clock,
  });

  @override
  String get name => 'gh-sync';

  @override
  String get description =>
      're-apply issue/PR links, board cards and fields, milestones, checklists';

  @override
  Future<GateResult> publish(Workspace ws, AgentctlConfig? config) => ghSync(
    ws,
    arg(0, 'topic'),
    gitHubOf(),
    say,
    board: boardFor(config),
    config: config,
    read: trustedRootOf().read,
    repoFor: repoForOf(),
    clock: clock,
  );
}
