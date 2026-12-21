import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show envDir;
import 'package:agentctl/src/feature/presentation/local_env_files.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class DevEnvCommand extends GateCommand {
  @override
  String get name => 'dev-env';

  @override
  String get description =>
      'a dummy .env.dev from .env.example, unless one exists';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    final bool wrote = writeDummyEnv(ws);
    return GateResult(
      'dev-env',
      ok: ws.exists('$envDir/.env.dev'),
      summary: wrote
          ? '$envDir/.env.dev from .env.example (dummy values, no secrets)'
          : '$envDir/.env.dev ${ws.exists('$envDir/.env.dev') ? 'exists, left alone' : 'not written: no .env.example'}',
    );
  }
}
