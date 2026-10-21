import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/orchestrator/tracking.dart';
import 'package:agentctl/src/orchestrator/trusted_root.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `gh-sync`.
@Injectable(as: AgentctlCommand)
class GhSyncCommand extends GateCommand {
  @override
  String get name => 'gh-sync';

  @override
  String get description =>
      're-apply issue/PR links, board cards and fields, milestones, checklists';

  @override
  Future<GateResult> gate() async {
    final ws = workspace;
    await requireTools(ws);
    final c = GetIt.instance<ConfigRepositoryInterface>().board().orThrow();
    return ghSync(
      ws,
      arg(0, 'topic'),
      GetIt.instance<GitHubRepositoryInterface>(),
      say,
      board: c == null ? null : GetIt.instance<BoardFor>()(c.board),
      config: c,
      read: GetIt.instance<TrustedRoot>().read,
      repoFor: GetIt.instance<RepoFor>(),
    );
  }
}
