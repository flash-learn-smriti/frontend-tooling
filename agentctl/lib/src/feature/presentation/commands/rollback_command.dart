import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/feature/presentation/rollback.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/orchestrator/locks.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `rollback`.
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
    final ws = workspace;
    await requireTools(ws);
    final lock = RunLock.acquire(StatePaths.forTopic(arg(0, 'topic')).runLock);
    try {
      return await rollback(
        ws,
        arg(0, 'topic'),
        arg(1, 'step'),
        GetIt.instance<GitHubRepositoryInterface>(),
        say,
        yes: argResults!.flag('yes'),
        repoFor: GetIt.instance<RepoFor>(),
      );
    } finally {
      lock.release();
    }
  }
}
