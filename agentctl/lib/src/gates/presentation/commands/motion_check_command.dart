import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/motion_check.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class MotionCheckCommand extends GateCommand {
  MotionCheckCommand({required super.workspaceOf});

  @override
  String get name => 'motion-check';

  @override
  String get description => 'lib files that animate with no reduce-motion gate';

  @override
  Future<GateResult> gate() async => motionCheckGate(workspace);
}
