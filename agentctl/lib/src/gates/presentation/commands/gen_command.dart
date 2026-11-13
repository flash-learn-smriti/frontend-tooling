import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/agent_tools.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `gen <package>`.
@Injectable(as: AgentctlCommand)
class GenCommand extends GateCommand {
  @override
  String get name => 'gen';

  @override
  String get description =>
      'agents: build_runner + gen-l10n in one package, errors only';

  @override
  Future<GateResult> gate() => generate(
    workspace,
    arg(0, 'package'),
    host: GetIt.instance<HostEnvironment>(),
  );
}
