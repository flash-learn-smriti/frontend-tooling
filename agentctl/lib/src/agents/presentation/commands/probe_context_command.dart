import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/presentation/probe_context.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class ProbeContextCommand extends AgentctlCommand {
  ProbeContextCommand() {
    argParser
      ..addOption('role')
      ..addOption('model');
  }

  @override
  String get name => 'probe-context';

  @override
  String get description =>
      'real claude -p runs (costs tokens): the starting context of each '
      'system-prompt variant';

  @override
  Future<int> run() async {
    final Workspace workspace = GetIt.instance<Workspace>();
    out.writeln(
      await probeContext(
        workspace,
        runnerFor: GetIt.instance<AgentRunnerFor>(),
        host: GetIt.instance<HostEnvironment>(),
        files: GetIt.instance<FileStore>(),
        control: GetIt.instance<ProcessControl>(),
        config: GetIt.instance<ConfigFiles>().at(
          workspace.abs(HostProfile.current.agentctlPath('config.yaml')),
        ),
        git: GetIt.instance<GitRepositoryInterface>(),
        topic: arg(0, 'topic'),
        stepId: arg(1, 'step'),
        roleName: argResults!.option('role') ?? 'implementer',
        model: argResults!.option('model') ?? 'haiku',
      ),
    );
    return 0;
  }
}
