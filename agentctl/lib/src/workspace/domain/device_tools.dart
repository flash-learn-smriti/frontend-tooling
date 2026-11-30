import '../../core/result.dart';
import 'host_tools.dart';
import 'workspace.dart';

/// Stops with the fix when the gate sandbox lacks what a device test needs:
/// Xvfb on its PATH, and the SDK's linux-x64 engine artifacts.
Future<void> requireDeviceTools(Workspace ws, String sdk) async {
  if (!sandboxPath.any((d) => ws.files.exists('$d/Xvfb'))) {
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
