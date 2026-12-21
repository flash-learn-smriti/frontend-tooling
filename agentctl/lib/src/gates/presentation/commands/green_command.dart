import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class GreenCommand extends GateCommand {
  GreenCommand() {
    argParser.addOption('config');
  }

  @override
  String get name => 'green';

  @override
  String get description =>
      'planned tests pass untouched, no stubs, verify ok, diff in scope';

  @override
  Future<GateResult> gate() async {
    final StepContext ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: GetIt.instance<GitRepositoryInterface>(),
    );
    final String? config = argResults!.option('config');
    return green(
      ctx,
      configFiles: GetIt.instance<ConfigFiles>(),
      configPath: config,
      selfHosting:
          config != null &&
          GetIt.instance<HostEnvironment>()['AGENT_SELF_HOSTING'] == '1',
    );
  }

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-green';
}
