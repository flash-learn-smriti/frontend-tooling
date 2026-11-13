import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/local_env_files.dart';
import 'package:injectable/injectable.dart';

/// `env-check`.
@Injectable(as: AgentctlCommand)
class EnvCheckCommand extends GateCommand {
  @override
  String get name => 'env-check';

  @override
  String get description => 'which env keys the bake has — never their values';

  @override
  Future<GateResult> gate() async => envCheck(workspace);
}
