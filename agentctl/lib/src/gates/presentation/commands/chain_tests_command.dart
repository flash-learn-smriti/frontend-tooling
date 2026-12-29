import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:injectable/injectable.dart';

/// The `chain-tests` tier is composed by the orchestrator (`TieredGates`): the
/// sandboxed `chain-gate --skip-static` and the unsandboxed `remote-tests` run
/// at the same time and their verdicts are merged. It is not a single gate.
@Injectable(as: AgentctlCommand)
class ChainTestsCommand extends GateCommand {
  ChainTestsCommand({required super.workspaceOf}) {
    argParser.addOption('base');
  }

  @override
  String get name => 'chain-tests';

  @override
  String get description =>
      'the chain tests tier: chain-gate --skip-static plus remote-tests, merged '
      'by the orchestrator (run those two commands to check by hand)';

  @override
  Future<GateResult> gate() async => throw GateError(
    '$name is composed by the chain run; run `chain-gate --skip-static` and '
    '`remote-tests` instead',
  );
}
