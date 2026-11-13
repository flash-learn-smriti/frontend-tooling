import 'dart:convert';

import 'package:agentctl/src/agents/domain/agent_env.dart';
import 'package:agentctl/src/agents/domain/agent_settings.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `sandbox-settings <role>`.
@Injectable(as: AgentctlCommand)
class SandboxSettingsCommand extends AgentctlCommand {
  @override
  String get name => 'sandbox-settings';

  @override
  String get description =>
      'print the --settings an agent of <role> launches with';

  @override
  Future<int> run() async {
    final ws = GetIt.instance<Workspace>();
    final host = GetIt.instance<HostEnvironment>();
    final layout = await sandboxLayout(
      ws,
      await resolveFlutterSdk(ws.shell, files: ws.files, host: host),
      control: GetIt.instance<ProcessControl>(),
      host: host,
      git: GetIt.instance<GitRepositoryInterface>(),
    );
    out.writeln(
      const JsonEncoder.withIndent('  ').convert(
        agentSettings(
          layout,
          role(arg(0, 'role')),
          tooling: '<state dir>/tooling',
          files: ws.files,
        ),
      ),
    );
    return 0;
  }
}
