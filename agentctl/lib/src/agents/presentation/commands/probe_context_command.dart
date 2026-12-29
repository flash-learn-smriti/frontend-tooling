import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/presentation/probe_context.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class ProbeContextCommand extends AgentctlCommand {
  ProbeContextCommand({
    required this.workspaceOf,
    required this.runnerFor,
    required this.host,
    required this.files,
    required this.control,
    required this.configFiles,
    required this.gitOf,
  }) {
    argParser
      ..addOption('role')
      ..addOption('model');
  }

  final Provide<Workspace> workspaceOf;
  final AgentRunnerFor runnerFor;
  final HostEnvironment host;
  final FileStore files;
  final ProcessControl control;
  final ConfigFiles configFiles;
  final Provide<GitRepositoryInterface> gitOf;

  @override
  String get name => 'probe-context';

  @override
  String get description =>
      'real claude -p runs (costs tokens): the starting context of each '
      'system-prompt variant';

  @override
  Future<int> run() async {
    final Workspace workspace = workspaceOf();
    out.writeln(
      await probeContext(
        workspace,
        runnerFor: runnerFor,
        host: host,
        files: files,
        control: control,
        config: configFiles.at(
          workspace.abs(HostProfile.current.agentctlPath('config.yaml')),
        ),
        git: gitOf(),
        topic: arg(0, 'topic'),
        stepId: arg(1, 'step'),
        roleName: argResults!.option('role') ?? 'implementer',
        model: argResults!.option('model') ?? 'haiku',
      ),
    );
    return 0;
  }
}
