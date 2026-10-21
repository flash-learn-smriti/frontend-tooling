import 'package:agentctl/src/commands/motion_check.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/result.dart';
import 'package:injectable/injectable.dart';

/// `motion-check`.
@Injectable(as: AgentctlCommand)
class MotionCheckCommand extends GateCommand {
  @override
  String get name => 'motion-check';

  @override
  String get description => 'lib files that animate with no reduce-motion gate';

  @override
  Future<GateResult> gate() async => motionCheckGate(workspace);
}
