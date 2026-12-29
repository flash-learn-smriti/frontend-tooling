import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart'
    show RepoForProvider;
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
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class RestackCommand extends GateCommand {
  RestackCommand({
    required super.workspaceOf,
    required this.configOf,
    required this.gitHubOf,
    required this.boardForOf,
    required this.repoForOf,
    required this.host,
    required this.locks,
    required this.clock,
  });

  final Provide<ConfigRepositoryInterface> configOf;
  final Provide<GitHubRepositoryInterface> gitHubOf;
  final BoardForProvider boardForOf;
  final RepoForProvider repoForOf;
  final HostEnvironment host;
  final LockStore locks;
  final Clock clock;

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
    final AgentctlConfig? c = configOf().board().orThrow();
    final List<String> lines;
    final RunLock lock = RunLock.acquire(
      StatePaths.forTopic(topic, host: host, files: ws.files).runLock,
      locks: locks,
      clock: clock,
    );
    try {
      lines = await restack(
        ws,
        topic,
        Plan.load(ws, topic),
        gitHubOf(),
        board: c == null ? null : boardForOf()(c.board),
        repo: repoForOf()(ws),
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
