import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/bench_gate.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class BenchCommand extends GateCommand {
  BenchCommand({required super.workspaceOf}) {
    argParser
      ..addFlag('write-baseline', negatable: false)
      ..addOption(
        'runs',
        help: 'full runs to take the median of (1, or 3 with --write-baseline)',
      );
  }

  @override
  String get name => 'bench';

  @override
  String get description =>
      'report-only benchmark time, instructions and memory vs benchmark/baseline.json';

  @override
  Future<GateResult> gate() {
    final bool writeBaseline = argResults!.flag('write-baseline');
    final String? option = argResults!.option('runs');
    final int? runs = option == null
        ? (writeBaseline ? 3 : 1)
        : int.tryParse(option);
    if (runs == null || runs < 1) {
      throw GateError('--runs takes a whole number from 1, not "$option"');
    }
    return bench(workspace, writeBaseline: writeBaseline, runs: runs);
  }
}
