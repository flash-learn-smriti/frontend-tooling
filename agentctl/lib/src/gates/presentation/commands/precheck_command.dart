import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/commands/step_verdict_command.dart';
import 'package:agentctl/src/gates/presentation/static_verdicts.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class PrecheckCommand extends StepVerdictCommand {
  PrecheckCommand({
    required super.workspaceOf,
    required super.gitOf,
    required super.configFiles,
    required super.host,
  });

  @override
  String get name => 'precheck';

  @override
  String get description =>
      'agents: the diff-only verdicts of green and check, no tests';

  @override
  Future<GateResult> verdict(
    StepContext ctx, {
    required String? configPath,
    required bool selfHosting,
  }) => precheck(
    ctx,
    configFiles: configFiles,
    configPath: configPath,
    selfHosting: selfHosting,
  );
}
