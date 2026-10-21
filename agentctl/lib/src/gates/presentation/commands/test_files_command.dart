import 'package:agentctl/src/commands/agent_tools.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/result.dart';
import 'package:injectable/injectable.dart';

/// `t <test files>`.
@Injectable(as: AgentctlCommand)
class TestFilesCommand extends GateCommand {
  @override
  String get name => 't';

  @override
  String get description =>
      'agents: run test files, list only failures (no raw flutter test)';

  @override
  Future<GateResult> gate() => testFiles(workspace, argResults!.rest);
}
