import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/agent_tools.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class TestFilesCommand extends GateCommand {
  TestFilesCommand({required super.workspaceOf});

  @override
  String get name => 't';

  @override
  String get description =>
      'agents: run test files, list only failures (no raw flutter test)';

  @override
  Future<GateResult> gate() => testFiles(workspace, argResults!.rest);
}
