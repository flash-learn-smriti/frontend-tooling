library;

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/gen.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostLayout;

const int errorLines = 8;

const int maxFailing = 10;

class _TestTally {
  int passed = 0;
  final List<String> failing = <String>[];
  final List<String> loadErrors = <String>[];
}

Future<GateResult> testFiles(Workspace ws, List<String> files) async {
  if (files.isEmpty) {
    throw GateError('t: name the test files to run');
  }
  final Map<String, List<String>> byPackage = _byPackage(files);
  final _TestTally tally = _TestTally();
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> rel,
      )
      in byPackage.entries) {
    _tally(tally, dir, await _runPackage(ws, dir, rel));
  }
  final bool ok = tally.failing.isEmpty && tally.loadErrors.isEmpty;
  return GateResult('t', ok: ok, summary: _summary(tally), data: _data(tally));
}

Map<String, List<String>> _byPackage(List<String> files) {
  final Map<String, List<String>> byPackage = <String, List<String>>{};
  for (final String file in files) {
    final String? dir = Workspace.owningPackage(file);
    if (dir == null || !file.endsWith('_test.dart')) {
      throw GateError('t: $file is not a package test file (*_test.dart)');
    }
    byPackage
        .putIfAbsent(dir, () => <String>[])
        .add(p.posix.relative(file, from: dir));
  }
  return byPackage;
}

Future<TestRun> _runPackage(Workspace ws, String dir, List<String> rel) async {
  try {
    return await runFlutterTests(ws, dir, rel);
  } on DisplayUnavailable catch (e) {
    throw GateError('device runs happen in the gates: ${e.reason}');
  }
}

void _tally(_TestTally tally, String dir, TestRun run) {
  tally.passed += run.tests.where((TestOutcome t) => t.passed).length;
  for (final String e in run.loadErrors) {
    final String side = isTestSideLoadError(e) ? '[test-side] ' : '';
    tally.loadErrors.add('$dir: $side${_head(e)}');
  }
  for (final TestOutcome t in run.failing) {
    tally.failing.add(_failingLine(dir, t));
  }
}

String _failingLine(String dir, TestOutcome t) {
  final String file = '$dir/${packageRelative(t.file, dir)}';
  final String error = t.errors.isEmpty ? '' : '\n${_head(t.errors.first)}';
  final String tag = isTestSideCase(t) ? _testSideTag(t) : '';
  return '$file: ${t.name}$tag$error';
}

String _summary(_TestTally tally) => <String>[
  '${tally.passed} passed',
  if (tally.failing.isNotEmpty) '${tally.failing.length} failed',
  if (tally.loadErrors.isNotEmpty) '${tally.loadErrors.length} did not compile',
].join(', ');

Map<String, Object?> _data(_TestTally tally) => <String, Object?>{
  'passed': tally.passed,
  if (tally.failing.isNotEmpty)
    'failing': tally.failing.take(maxFailing).toList(),
  if (tally.loadErrors.isNotEmpty) 'load_errors': tally.loadErrors,
};

String packageRelative(String file, String dir) {
  final int i = file.lastIndexOf('$dir/');
  return i < 0
      ? file.substring(file.indexOf('test/'))
      : file.substring(i + dir.length + 1);
}

String _testSideTag(TestOutcome t) {
  final String? hint = t.errors.map(harnessHint).nonNulls.firstOrNull;
  return hint == null ? ' [test-side]' : ' [test-side: $hint]';
}

String _head(String error) {
  final List<String> lines = error.trim().split('\n');
  return <String>[
    ...lines.take(errorLines),
    if (lines.length > errorLines) '… ${lines.length - errorLines} more lines',
  ].join('\n');
}

Future<GateResult> generate(Workspace ws, String package) async {
  final GenOutcome r;
  try {
    r = await generatePackage(
      package,
      exists: ws.exists,
      read: ws.read,
      run: (String exe, List<String> args, String cwd) async {
        final ProcResult r = await ws.run(exe, args, cwd: cwd);
        return (exitCode: r.exitCode, output: r.output);
      },
      packageRoots: HostLayout.codeRoots,
    );
  } on GenUsageError catch (e) {
    throw GateError(e.message);
  }
  return GateResult(
    'gen',
    ok: r.ok,
    summary: r.summary,
    data: <String, Object?>{if (r.errors.isNotEmpty) 'errors': r.errors},
  );
}
