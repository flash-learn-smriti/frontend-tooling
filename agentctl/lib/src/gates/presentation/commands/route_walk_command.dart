import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/di/platform_runners.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/platform_gates.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class RouteWalkCommand extends GateCommand {
  RouteWalkCommand({required super.workspaceOf, required this.configOf});

  final Provide<ConfigRepositoryInterface> configOf;

  @override
  String get name => 'route-walk';

  @override
  String get description =>
      'the platforms.route_walk on its host, or locally when it has none';

  @override
  Future<GateResult> gate() async {
    final PlatformsConfig? cfg = HostProfile.current.platforms;
    if (cfg == null) {
      return GateResult(name, ok: true, summary: 'skipped: no platforms');
    }
    return routeWalkGate(
      cfg,
      sshRemoteRunner(workspace),
      zshLocalRunner(workspace),
      timeout: _budgets().gateTimeout(name),
    );
  }

  Budgets _budgets() => configOf().budgets().orThrow();
}
