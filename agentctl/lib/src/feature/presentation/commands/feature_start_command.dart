import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/feature/presentation/feature_start.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/sdk_manifest.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `feature-start`.
@Injectable(as: AgentctlCommand)
class FeatureStartCommand extends GateCommand {
  FeatureStartCommand() {
    argParser
      ..addFlag('force', negatable: false)
      ..addFlag('self-hosting', negatable: false);
  }

  @override
  String get name => 'feature-start';

  @override
  String get description =>
      'worktree ../<repo>-wk-<topic> on feat-<topic> from dev; '
      '--self-hosting: its agents may change tool/agentctl';

  @override
  Future<GateResult> gate() async {
    final ws = workspace;
    final rest = argResults!.rest;
    await requireTools(ws);
    final c = GetIt.instance<ConfigRepositoryInterface>().board().orThrow();
    final host = GetIt.instance<HostEnvironment>();
    final sdk = await resolveFlutterSdk(ws.shell, files: ws.files, host: host);
    // Records the SDK's manifest the first time this version is seen.
    await requireSdkUnchanged(ws.shell, sdk, host: host, files: ws.files);
    return featureStart(
      ws,
      arg(0, 'topic'),
      rest.length > 1 ? rest[1] : null,
      sdk,
      say,
      gh: GetIt.instance<GitHubRepositoryInterface>(),
      board: c == null ? null : GetIt.instance<BoardFor>()(c.board),
      repoFor: GetIt.instance<RepoFor>(),
      host: host,
      clock: GetIt.instance<Clock>(),
      force: argResults!.flag('force'),
      selfHosting: argResults!.flag('self-hosting'),
    );
  }
}
