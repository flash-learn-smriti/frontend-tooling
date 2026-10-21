import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/orchestrator/locks.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/stack.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/spec.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `restack`.
@Injectable(as: AgentctlCommand)
class RestackCommand extends GateCommand {
  @override
  String get name => 'restack';

  @override
  String get description =>
      'merge lower chains up the stack after a merge or a hand fix';

  @override
  Future<GateResult> gate() async {
    final ws = workspace;
    await requireTools(ws);
    final topic = arg(0, 'topic');
    final c = GetIt.instance<ConfigRepositoryInterface>().board().orThrow();
    final List<String> lines;
    final lock = RunLock.acquire(StatePaths.forTopic(topic).runLock);
    try {
      lines = await restack(
        ws,
        topic,
        Plan.load(ws, topic),
        GetIt.instance<GitHubRepositoryInterface>(),
        board: c == null ? null : GetIt.instance<BoardFor>()(c.board),
        repo: GetIt.instance<RepoFor>()(ws),
      );
    } finally {
      lock.release();
    }
    return GateResult(
      'restack',
      ok: true,
      summary: lines.isEmpty ? 'the stack is up to date' : lines.join('\n'),
    );
  }
}
