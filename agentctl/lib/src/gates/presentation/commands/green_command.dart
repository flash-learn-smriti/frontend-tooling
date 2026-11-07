import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `green <topic> <step>`.
@Injectable(as: AgentctlCommand)
class GreenCommand extends GateCommand {
  @override
  String get name => 'green';

  @override
  String get description => 'planned tests pass untouched, no stubs, verify ok';

  @override
  Future<GateResult> gate() async {
    final ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: GetIt.instance<GitRepositoryInterface>(),
    );
    return green(ctx);
  }

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-green';
}
