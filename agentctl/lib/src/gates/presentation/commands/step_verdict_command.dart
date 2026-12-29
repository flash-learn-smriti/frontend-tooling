import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';

abstract class StepVerdictCommand extends GateCommand {
  StepVerdictCommand({
    required super.workspaceOf,
    required this.gitOf,
    required this.configFiles,
    required this.host,
  }) {
    argParser.addOption('config');
  }

  final Provide<GitRepositoryInterface> gitOf;
  final ConfigFiles configFiles;
  final HostEnvironment host;

  Future<GateResult> verdict(
    StepContext ctx, {
    required String? configPath,
    required bool selfHosting,
  });

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-$name';

  @override
  Future<GateResult> gate() async {
    final StepContext ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: gitOf(),
    );
    final String? config = argResults!.option('config');
    return verdict(
      ctx,
      configPath: config,
      selfHosting: config != null && host['AGENT_SELF_HOSTING'] == '1',
    );
  }
}
