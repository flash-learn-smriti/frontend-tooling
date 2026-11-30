import '../../core/dart_source.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/test_paths.dart';
import '../../workspace/domain/virtual_display.dart';
import '../../workspace/domain/workspace.dart';
import 'flutter_tests.dart';

/// Runs the integration file [file] of [packageDir] on a virtual display,
/// each top-level case in a process of its own: cases in one process share
/// the app's statics, timers and plugin state, so one case's leftovers
/// would decide the next one's outcome.
Future<TestRun> runDeviceTest(
  Workspace ws,
  String packageDir,
  String file,
) async {
  final List<String>? names = _caseNames(ws, '$packageDir/$file');
  if (names == null) return _deviceRun(ws, packageDir, [file]);
  return combineRuns([
    for (final String name in names)
      await _deviceRun(ws, packageDir, [
        '--name',
        '^${RegExp.escape(name)}\$',
        file,
      ]),
  ]);
}

/// The names of the top-level cases in the file at [path], or null when it
/// runs whole: fewer than two cases, or names a `--name` can't pin exactly
/// (a `group`, an interpolated name, an unreadable file).
List<String>? _caseNames(Workspace ws, String path) {
  if (!ws.exists(path)) return null;
  final List<String> declarations = testDeclarations(ws.read(path));
  final names = <String>{
    for (final String d in declarations)
      if (d.startsWith('testWidgets: ')) d.substring('testWidgets: '.length),
  };
  if (names.length < 2 ||
      names.length != declarations.length ||
      names.any((String n) => n.contains(r'$'))) {
    return null;
  }
  return names.toList();
}

Future<TestRun> _deviceRun(
  Workspace ws,
  String packageDir,
  List<String> selection,
) async {
  final ProcResult r = await _onDisplay(ws, 'flutter', [
    'test',
    '--no-pub',
    '-d',
    'linux',
    '--reporter',
    'json',
    ...selection,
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
