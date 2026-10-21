import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/orchestrator/entry.dart';
import 'package:agentctl/src/orchestrator/gate_override.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `run-chain <topic> <NN> [--retry] [--override=] [--reason=]`.
@Injectable(as: AgentctlCommand)
class RunChainCommand extends AgentctlCommand {
  RunChainCommand() {
    argParser
      ..addFlag('retry', negatable: false)
      ..addOption('override')
      ..addOption('reason');
  }

  @override
  String get name => 'run-chain';

  @override
  String get description =>
      'one autonomous chain run (resumes where it stopped; --retry: run '
      'although nothing changed since its halt; --override: replace the '
      "halted step gate's verdict once)";

  @override
  Future<int> run() async {
    final topic = arg(0, 'topic');
    final chain = arg(1, 'chain');
    final number =
        int.tryParse(chain) ??
        (throw GateError('"$chain" is not a chain number'));
    final results = argResults!;
    return await runChainCommand(
      GetIt.instance<Workspace>(),
      topic,
      number,
      retry: results.flag('retry'),
      gateOverride: results.wasParsed('override')
          ? GateOverride(
              results.option('override')!,
              results.option('reason') ??
                  (throw GateError('$name: missing --reason=<value>\n$usage')),
            )
          : null,
    );
  }
}
