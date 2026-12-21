import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/static_verdicts.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class PrecheckCommand extends GateCommand {
  PrecheckCommand() {
    argParser.addOption('config');
  }

  @override
  String get name => 'precheck';

  @override
  String get description =>
      'agents: the diff-only verdicts of green and check, no tests';

  @override
  Future<GateResult> gate() async {
    final StepContext ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: GetIt.instance<GitRepositoryInterface>(),
    );
    final String? config = argResults!.option('config');
    return precheck(
      ctx,
      configFiles: GetIt.instance<ConfigFiles>(),
      configPath: config,
      selfHosting:
          config != null &&
          GetIt.instance<HostEnvironment>()['AGENT_SELF_HOSTING'] == '1',
    );
  }

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-precheck';
}
