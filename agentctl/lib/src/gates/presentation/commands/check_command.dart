import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `check <topic> <step> [--config=<path>]`.
@Injectable(as: AgentctlCommand)
class CheckCommand extends GateCommand {
  CheckCommand() {
    argParser.addOption('config');
  }

  @override
  String get name => 'check';

  @override
  String get description =>
      'cases present, in scope, no forbid:, goldens declared, tests intact';

  @override
  Future<GateResult> gate() async {
    final ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: GetIt.instance<GitRepositoryInterface>(),
    );
    return check(
      ctx,
      configFiles: GetIt.instance<ConfigFiles>(),
      configPath: argResults!.option('config'),
      selfHosting:
          GetIt.instance<HostEnvironment>()['AGENT_SELF_HOSTING'] == '1',
    );
  }

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-check';
}
