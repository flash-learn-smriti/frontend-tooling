import '../../workspace/domain/shell.dart';
import '../../workspace/domain/test_paths.dart';
import '../../workspace/domain/virtual_display.dart';
import '../../workspace/domain/workspace.dart';
import 'flutter_tests.dart';

/// Runs the integration file [file] of [packageDir] alone on a virtual display.
Future<TestRun> runDeviceTest(
  Workspace ws,
  String packageDir,
  String file,
) async {
  final ProcResult r = await _onDisplay(ws, 'flutter', [
    'test',
    '--no-pub',
    '-d',
    'linux',
    '--reporter',
    'json',
    file,
  ], cwd: packageDir);
  return TestRun.parse(r);
}

/// Runs [exe] with [args] on a fresh virtual display and the file timeout.
Future<ProcResult> _onDisplay(
  Workspace ws,
  String exe,
  List<String> args, {
  String? cwd,
}) async {
  final VirtualDisplay display = ws.devices.display();
  final Map<String, String> env = await display.start();
  try {
    return await ws.runWithEnv(
      exe,
      args,
      cwd: cwd,
      env: {...gateTestEnv, ...env},
      timeout: ws.devices.fileTimeout,
    );
  } finally {
    await display.stop();
  }
}

/// Joins [runs]: first non-zero exit code, every case and load error, the last
/// non-empty raw tail.
TestRun combineRuns(List<TestRun> runs) {
  var exitCode = 0;
  var rawTail = '';
  for (final TestRun r in runs) {
    if (exitCode == 0) exitCode = r.exitCode;
    if (r.rawTail.isNotEmpty) rawTail = r.rawTail;
  }
  return TestRun(
    exitCode,
    [for (final TestRun r in runs) ...r.tests],
    [for (final TestRun r in runs) ...r.loadErrors],
    rawTail,
  );
}

/// Runs the verify [command]; a `-d linux` one gets the display and the file
/// timeout, any other runs through bash as before.
Future<ProcResult> runVerifyCommand(Workspace ws, String command) async {
  if (!isDeviceCommand(command)) return ws.bash(command);
  return _onDisplay(ws, 'bash', ['-c', command]);
}
