import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: SandboxLauncher)
class RunShLauncher implements SandboxLauncher {
  RunShLauncher(this.shell, this.paths);

  final Shell shell;
  final StatePaths paths;

  @override
  Future<ProcResult> run(
    List<String> command, {
    required String cwd,
    required Map<String, String> env,
    Duration? timeout,
  }) => shell.runWithEnv(
    'bash',
    <String>[paths.runSh, ...command],
    cwd: cwd,
    env: env,
    timeout: timeout,
  );
}
