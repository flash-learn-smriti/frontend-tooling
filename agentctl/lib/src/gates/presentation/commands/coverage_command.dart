import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/coverage.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class CoverageCommand extends GateCommand {
  CoverageCommand({required super.workspaceOf});

  @override
  String get name => 'coverage';

  @override
  String get description => "line coverage of a package's hand-written lib/";

  @override
  String get usage => 'coverage <package-dir>';

  @override
  Future<GateResult> gate() =>
      measureCoverage(workspace, arg(0, 'package-dir'));
}
