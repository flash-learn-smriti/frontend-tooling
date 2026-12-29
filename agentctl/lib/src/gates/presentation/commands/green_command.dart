import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/commands/step_verdict_command.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class GreenCommand extends StepVerdictCommand {
  GreenCommand({
    required super.workspaceOf,
    required super.gitOf,
    required super.configFiles,
    required super.host,
  });

  @override
  String get name => 'green';

  @override
  String get description =>
      'planned tests pass untouched, no stubs, verify ok, diff in scope';

  @override
  Future<GateResult> verdict(
    StepContext ctx, {
    required String? configPath,
    required bool selfHosting,
  }) => green(
    ctx,
    configFiles: configFiles,
    configPath: configPath,
    selfHosting: selfHosting,
  );
}
