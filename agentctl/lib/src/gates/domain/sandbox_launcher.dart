import '../../workspace/domain/shell.dart';

/// Runs a command inside the gate sandbox. The exit code is data (D15).
abstract interface class SandboxLauncher {
  Future<ProcResult> run(
    List<String> command, {
    required String cwd,
    required Map<String, String> env,
    Duration? timeout,
  });
}
