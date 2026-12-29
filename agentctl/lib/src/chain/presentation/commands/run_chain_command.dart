import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/di/chain_run_root.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:args/args.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class RunChainCommand extends AgentctlCommand {
  RunChainCommand({required this.workspaceOf, required this.host}) {
    argParser
      ..addFlag('retry', negatable: false)
      ..addOption('override')
      ..addOption('reason');
  }

  final Provide<Workspace> workspaceOf;
  final HostEnvironment host;

  @override
  String get name => 'run-chain';

  @override
  String get description =>
      'one autonomous chain run (resumes where it stopped; --retry: run '
      'although nothing changed since its halt; --override: replace the '
      "halted step gate's verdict once)";

  @override
  Future<int> run() async {
    final String topic = arg(0, 'topic');
    final String chain = arg(1, 'chain');
    final int number =
        int.tryParse(chain) ??
        (throw GateError('"$chain" is not a chain number'));
    final ArgResults results = argResults!;
    return await runChainCommand(
      workspaceOf(),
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
      host: host,
    );
  }
}
