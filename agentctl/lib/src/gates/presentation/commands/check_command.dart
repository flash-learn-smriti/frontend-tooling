import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class CheckCommand extends GateCommand {
  CheckCommand({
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

  @override
  String get name => 'check';

  @override
  String get description =>
      'cases present, in scope, no forbid:, goldens declared, tests intact';

  @override
  Future<GateResult> gate() async {
    final StepContext ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: gitOf(),
    );
    return check(
      ctx,
      configFiles: configFiles,
      configPath: argResults!.option('config'),
      selfHosting: host['AGENT_SELF_HOSTING'] == '1',
    );
  }

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-check';
}
