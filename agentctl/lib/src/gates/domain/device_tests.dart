import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/gates/domain/test_run.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

/// ponytail: Runs each top-level case in its own process, because cases in one
/// process share the app's statics, timers and plugin state.
Future<TestRun> runDeviceTest(
  Workspace ws,
  String packageDir,
  String file,
) async {
  final List<String>? names = _caseNames(ws, '$packageDir/$file');
  if (names == null) {
    return _deviceRun(ws, packageDir, <String>[file]);
  }
  return combineRuns(<TestRun>[
    for (final String name in names)
      await _deviceRun(ws, packageDir, <String>[
        '--name',
        '^${RegExp.escape(name)}\$',
        file,
      ]),
  ]);
}

/// ponytail: Returns null and runs the file whole for fewer than two cases or
/// names `--name` cannot pin exactly (group, interpolated name, unreadable
/// file).
List<String>? _caseNames(Workspace ws, String path) {
  if (!ws.exists(path)) {
    return null;
  }
  return _pinnableNames(testDeclarations(ws.read(path)));
}

List<String>? _pinnableNames(List<String> declarations) {
  final Set<String> names = <String>{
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
  final ProcResult r = await _onDisplay(ws, 'flutter', <String>[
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

Future<ProcResult> _onDisplay(
  Workspace ws,
  String exe,
  List<String> args, {
  String? cwd,
  Map<String, String> env = const <String, String>{},
}) async {
  final VirtualDisplay display = ws.devices.display();
  final Map<String, String> displayEnv = await display.start();
  try {
    return await ws.runWithEnv(
      exe,
      args,
      cwd: cwd,
      env: <String, String>{...gateTestEnv, ...env, ...displayEnv},
      timeout: ws.devices.fileTimeout,
    );
  } finally {
    await display.stop();
  }
}

TestRun combineRuns(List<TestRun> runs) {
  int exitCode = 0;
  String rawTail = '';
  for (final TestRun r in runs) {
    if (exitCode == 0) {
      exitCode = r.exitCode;
    }
    if (r.rawTail.isNotEmpty) {
      rawTail = r.rawTail;
    }
  }
  return TestRun(
    exitCode,
    <TestOutcome>[for (final TestRun r in runs) ...r.tests],
    <String>[for (final TestRun r in runs) ...r.loadErrors],
    rawTail,
  );
}

/// ponytail: Runs with `LINT_BASE` empty: a step's `just lint` has no step to
/// scope the change rules to, so they would flag the chain's earlier removals;
/// the check gate runs them with `--step`.
Future<ProcResult> runVerifyCommand(Workspace ws, String command) async {
  if (!isDeviceCommand(command)) {
    return ws.runWithEnv('zsh', <String>['-c', command], env: verifyEnv);
  }
  return _onDisplay(ws, 'zsh', <String>['-c', command], env: verifyEnv);
}

const Map<String, String> verifyEnv = <String, String>{'LINT_BASE': ''};
