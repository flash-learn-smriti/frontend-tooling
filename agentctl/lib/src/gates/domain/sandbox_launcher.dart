import 'package:agentctl/src/workspace/domain/shell.dart';

abstract interface class SandboxLauncher {
  Future<ProcResult> run(
    List<String> command, {
    required String cwd,
    required Map<String, String> env,
    Duration? timeout,
  });
}
