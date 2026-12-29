import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart'
    show RepoForProvider;
import 'package:agentctl/src/feature/presentation/feature_finish.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class FeatureFinishCommand extends GateCommand {
  FeatureFinishCommand({
    required super.workspaceOf,
    required this.configOf,
    required this.gitHubOf,
    required this.boardForOf,
    required this.repoForOf,
    required this.host,
    required this.locks,
    required this.clock,
  }) {
    argParser.addFlag('yes', negatable: false);
  }

  final Provide<ConfigRepositoryInterface> configOf;
  final Provide<GitHubRepositoryInterface> gitHubOf;
  final BoardForProvider boardForOf;
  final RepoForProvider repoForOf;
  final HostEnvironment host;
  final LockStore locks;
  final Clock clock;

  @override
  String get name => 'feature-finish';

  @override
  String get description =>
      'close out a merged feature; --yes: skip the prompt';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    await requireTools(ws);
    final AgentctlConfig? c = configOf().board().orThrow();
    final String topic = arg(0, 'topic');
    final StatePaths state = StatePaths.forTopic(
      topic,
      host: host,
      files: ws.files,
    );
    final RunLock lock = RunLock.acquire(
      state.runLock,
      locks: locks,
      clock: clock,
    );
    try {
      return await featureFinish(
        ws,
        topic,
        gitHubOf(),
        say,
        yes: argResults!.flag('yes'),
        board: c == null ? null : boardForOf()(c.board),
        repoFor: repoForOf(),
        state: state,
      );
    } finally {
      lock.release();
    }
  }
}
