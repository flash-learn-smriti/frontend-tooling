import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

Future<void> requireDeviceTools(Workspace ws, String sdk) async {
  final String path = await hostPath(ws);
  if (!sandboxPathFor(
    ws.files.exists,
    path: path,
  ).any((String d) => ws.files.exists('$d/Xvfb'))) {
    throw GateError(
      'device toolchain: Xvfb is not installed: mise run setup:system',
    );
  }
  if (!ws.files.exists('$sdk/bin/cache/artifacts/engine/linux-x64')) {
    throw GateError(
      'device toolchain: linux-x64 engine artifacts are missing: '
      'flutter precache --linux',
    );
  }
}
