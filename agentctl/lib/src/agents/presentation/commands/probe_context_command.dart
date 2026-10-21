import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/commands/probe_context.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `probe-context <topic> <step> [--role=] [--model=]`.
@Injectable(as: AgentctlCommand)
class ProbeContextCommand extends AgentctlCommand {
  ProbeContextCommand() {
    argParser
      ..addOption('role')
      ..addOption('model');
  }

  @override
  String get name => 'probe-context';

  @override
  String get description =>
      'real claude -p runs (costs tokens): the starting context of each '
      'system-prompt variant';

  @override
  Future<int> run() async {
    out.writeln(
      await probeContext(
        GetIt.instance<Workspace>(),
        runnerFor: GetIt.instance<AgentRunnerFor>(),
        topic: arg(0, 'topic'),
        stepId: arg(1, 'step'),
        roleName: argResults!.option('role') ?? 'implementer',
        model: argResults!.option('model') ?? 'haiku',
      ),
    );
    return 0;
  }
}
