import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart'
    show RepoForProvider;
import 'package:agentctl/src/feature/presentation/publish_milestone.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class PublishMilestoneCommand extends GateCommand {
  PublishMilestoneCommand({
    required super.workspaceOf,
    required this.configOf,
    required this.gitHubOf,
    required this.boardForOf,
    required this.repoForOf,
  });

  final Provide<ConfigRepositoryInterface> configOf;
  final Provide<GitHubRepositoryInterface> gitHubOf;
  final BoardForProvider boardForOf;
  final RepoForProvider repoForOf;

  @override
  String get name => 'publish-milestone';

  @override
  String get description =>
      'commit docs/milestones/<slug>.md to dev, then milestone, issues, board (main checkout)';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    await requireTools(ws);
    final AgentctlConfig c =
        configOf().board().orThrow() ??
        (throw GateError(
          '${HostProfile.current.agentctlPath('config.yaml')} not found or has no board — publish-milestone needs the board config',
        ));
    return publishMilestone(
      ws,
      arg(0, 'slug'),
      gh: gitHubOf(),
      board: boardForOf()(c.board),
      config: c,
      repo: repoForOf()(ws),
      say: say,
    );
  }
}
