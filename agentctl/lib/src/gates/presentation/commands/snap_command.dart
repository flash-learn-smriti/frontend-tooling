import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/snap_gate.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `snap <topic> <step>`.
@Injectable(as: AgentctlCommand)
class SnapCommand extends GateCommand {
  @override
  String get name => 'snap';

  @override
  String get description =>
      "render the step's declared goldens; stable, none undeclared";

  @override
  Future<GateResult> gate() async {
    final ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: GetIt.instance<GitRepositoryInterface>(),
    );
    return snap(ctx);
  }

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-snap';
}
