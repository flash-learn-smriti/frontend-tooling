/// Compact stand-ins for `flutter test` and codegen that writer agents run
/// instead of the raw commands: their output is re-sent on every later turn,
/// so it carries only what failed (W54).
library;

import 'package:path/path.dart' as p;

import '../../core/result.dart';
import '../../workspace/domain/host_environment.dart';
import '../../workspace/domain/virtual_display.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/flutter_tests.dart';
import '../domain/gen.dart';

/// Lines of one failing test's error that `t` keeps.
const errorLines = 8;

/// Failing tests `t` lists.
const maxFailing = 10;

/// `agentctl t <test files>`: runs workspace-relative test [files], each from
/// its package, and lists only the failures with the head of their errors.
Future<GateResult> testFiles(Workspace ws, List<String> files) async {
  if (files.isEmpty) throw GateError('t: name the test files to run');
  final byPackage = <String, List<String>>{};
  for (final file in files) {
    final dir = Workspace.owningPackage(file);
    if (dir == null || !file.endsWith('_test.dart')) {
      throw GateError('t: $file is not a package test file (*_test.dart)');
    }
    byPackage.putIfAbsent(dir, () => []).add(p.posix.relative(file, from: dir));
  }
  var passed = 0;
  final failing = <String>[];
  final loadErrors = <String>[];
  for (final MapEntry(key: dir, value: rel) in byPackage.entries) {
    final TestRun run;
    try {
      run = await runFlutterTests(ws, dir, rel);
    } on DisplayUnavailable catch (e) {
      throw GateError('device runs happen in the gates: ${e.reason}');
    }
    passed += run.tests.where((t) => t.passed).length;
    for (final e in run.loadErrors) {
      loadErrors.add('$dir: ${_head(e)}');
    }
    for (final t in run.failing) {
      final file = '$dir/${packageRelative(t.file, dir)}';
      final error = t.errors.isEmpty ? '' : '\n${_head(t.errors.first)}';
      failing.add('$file: ${t.name}$error');
    }
  }
  final ok = failing.isEmpty && loadErrors.isEmpty;
  return GateResult(
    't',
    ok: ok,
    summary: [
      '$passed passed',
      if (failing.isNotEmpty) '${failing.length} failed',
      if (loadErrors.isNotEmpty) '${loadErrors.length} did not compile',
    ].join(', '),
    data: {
      'passed': passed,
      if (failing.isNotEmpty) 'failing': failing.take(maxFailing).toList(),
      if (loadErrors.isNotEmpty) 'load_errors': loadErrors,
    },
  );
}

/// [file] relative to the package [dir], whatever the test folder is called.
String packageRelative(String file, String dir) {
  final i = file.lastIndexOf('$dir/');
  return i < 0
      ? file.substring(file.indexOf('test/'))
      : file.substring(i + dir.length + 1);
}

String _head(String error) {
  final lines = error.trim().split('\n');
  return [
    ...lines.take(errorLines),
    if (lines.length > errorLines) '… ${lines.length - errorLines} more lines',
  ].join('\n');
}

/// `agentctl gen <package>`: [generatePackage] on [ws]. Agents run
/// `bin/gen.dart` instead, which compiles without the rest of agentctl.
Future<GateResult> generate(
  Workspace ws,
  String package, {
  required HostEnvironment host,
}) async {
  final GenOutcome r;
  try {
    r = await generatePackage(
      package,
      exists: ws.exists,
      read: ws.read,
      run: (exe, args, cwd) async {
        final r = await ws.run(exe, args, cwd: cwd);
        return (exitCode: r.exitCode, output: r.output);
      },
      env: host['ENV'] ?? 'dev',
    );
  } on GenUsageError catch (e) {
    throw GateError(e.message);
  }
  return GateResult(
    'gen',
    ok: r.ok,
    summary: r.summary,
    data: {if (r.errors.isNotEmpty) 'errors': r.errors},
  );
}
