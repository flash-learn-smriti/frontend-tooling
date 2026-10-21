import 'package:agentctl/src/commands/agent_tools.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/result.dart';
import 'package:injectable/injectable.dart';

/// `gen <package>`.
@Injectable(as: AgentctlCommand)
class GenCommand extends GateCommand {
  @override
  String get name => 'gen';

  @override
  String get description =>
      'agents: build_runner + gen-l10n in one package, errors only';

  @override
  Future<GateResult> gate() => generate(workspace, arg(0, 'package'));
}
