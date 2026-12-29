import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/reporting/domain/estimates.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class EstimatesCommand extends GateCommand {
  EstimatesCommand({required super.workspaceOf, required this.configOf});

  final Provide<ConfigRepositoryInterface> configOf;

  @override
  String get name => 'estimates';

  @override
  String get description =>
      'median steps/day of the finished features, and the rate to plan with';

  @override
  Future<GateResult> gate() async {
    final AgentctlConfig? board = configOf().board().orThrow();
    return estimates(workspace, configured: board?.stepsPerDay ?? 10);
  }
}
