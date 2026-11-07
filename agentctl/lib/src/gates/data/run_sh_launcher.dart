import 'package:injectable/injectable.dart';

import '../../chain/domain/state_paths.dart';
import '../../workspace/domain/shell.dart';
import '../domain/sandbox_launcher.dart';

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
    [paths.runSh, ...command],
    cwd: cwd,
    env: env,
    timeout: timeout,
  );
}
