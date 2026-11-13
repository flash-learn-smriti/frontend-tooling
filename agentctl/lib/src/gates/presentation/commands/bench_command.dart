import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/bench_gate.dart';
import 'package:injectable/injectable.dart';

/// `bench [topic] [--write-baseline]`.
@Injectable(as: AgentctlCommand)
class BenchCommand extends GateCommand {
  BenchCommand() {
    argParser.addFlag('write-baseline', negatable: false);
  }

  @override
  String get name => 'bench';

  @override
  String get description =>
      'report-only benchmark medians vs benchmark/baseline.json';

  @override
  Future<GateResult> gate() =>
      bench(workspace, writeBaseline: argResults!.flag('write-baseline'));
}
