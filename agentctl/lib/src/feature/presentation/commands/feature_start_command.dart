import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart'
    show RepoForProvider;
import 'package:agentctl/src/feature/presentation/feature_start.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/sdk_manifest.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class FeatureStartCommand extends GateCommand {
  FeatureStartCommand({
    required super.workspaceOf,
    required this.configOf,
    required this.gitHubOf,
    required this.boardForOf,
    required this.repoForOf,
    required this.host,
    required this.clock,
  }) {
    argParser
      ..addFlag('force', negatable: false)
      ..addFlag('self-hosting', negatable: false);
  }

  final Provide<ConfigRepositoryInterface> configOf;
  final Provide<GitHubRepositoryInterface> gitHubOf;
  final BoardForProvider boardForOf;
  final RepoForProvider repoForOf;
  final HostEnvironment host;
  final Clock clock;

  @override
  String get name => 'feature-start';

  @override
  String get description =>
      'worktree ../<repo>-wk-<topic> on feat-<topic> from dev; '
      '--self-hosting: its agents may change tool/agentctl';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    final List<String> rest = argResults!.rest;
    await requireTools(ws);
    final AgentctlConfig? c = configOf().board().orThrow();
    final String sdk = await resolveHostSdk(
      ws.shell,
      files: ws.files,
      host: host,
    );
    await requireSdkUnchanged(sdk, host: host, files: ws.files);
    return featureStart(
      ws,
      arg(0, 'topic'),
      rest.length > 1 ? rest[1] : null,
      sdk,
      say,
      gh: gitHubOf(),
      board: c == null ? null : boardForOf()(c.board),
      repoFor: repoForOf(),
      host: host,
      clock: clock,
      force: argResults!.flag('force'),
      selfHosting: argResults!.flag('self-hosting'),
    );
  }
}
