import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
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
class RestackCommand extends GateCommand {
  @override
  String get name => 'restack';

  @override
  String get description =>
      'merge lower chains up the stack after a merge or a hand fix';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    await requireTools(ws);
    final String topic = arg(0, 'topic');
    final AgentctlConfig? c = GetIt.instance<ConfigRepositoryInterface>()
        .board()
        .orThrow();
    final List<String> lines;
    final RunLock lock = RunLock.acquire(
      StatePaths.forTopic(
        topic,
        host: GetIt.instance<HostEnvironment>(),
        files: ws.files,
      ).runLock,
      locks: GetIt.instance<LockStore>(),
      clock: GetIt.instance<Clock>(),
    );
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
