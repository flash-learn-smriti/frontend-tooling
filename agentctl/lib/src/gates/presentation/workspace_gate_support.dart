import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/base_failures.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/human_only_failures.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

Future<TestRun> agentctlSuite(Workspace ws) async {
  final ProcResult analysis = await ws.run('dart', <String>[
    'analyze',
    '--fatal-infos',
  ], cwd: agentctlDir);
  if (!analysis.ok) {
    return TestRun(analysis.exitCode, const <TestOutcome>[], <String>[
      'dart analyze --fatal-infos failed',
    ], 'dart analyze --fatal-infos failed:\n${tail(analysis.output)}');
  }
  return runPackageTests(ws, agentctlDir, coverage: true);
}

String failureReport(Map<String, TestRun> failing) {
  final StringBuffer out = StringBuffer();
  for (final MapEntry<String, TestRun>(key: String dir, value: TestRun run)
      in failing.entries) {
    out.writeln(
      '$dir: ${run.compiled ? '${run.failing.length} failing' : 'does not compile'}',
    );
    if (run.failing.isEmpty || !run.compiled) {
      out.writeln(tail(run.rawTail, 30));
      continue;
    }
    for (final TestOutcome t in run.failing) {
      out.writeln('  ${t.name}');
      if (t.errors.isNotEmpty) {
        out.writeln('    ${t.errors.first.split('\n').first}');
      }
    }
  }
  return tail(out.toString(), 120);
}

String? readLcov(Workspace ws, String dir) {
  final String path = ws.abs('$dir/coverage/lcov.info');
  return ws.files.exists(path) ? ws.files.read(path).orThrow() : null;
}

Map<String, List<String>> failingFilesByPackage(
  Map<String, TestRun> failing,
) => <String, List<String>>{
  for (final MapEntry<String, TestRun>(key: String dir, value: TestRun run)
      in failing.entries)
    if (run.compiled && run.failing.isNotEmpty)
      dir: <String>{
        for (final TestOutcome t in run.failing) packageRelative(t.file, dir),
      }.toList(),
};

Map<String, List<String>> failingPackageNames(Map<String, TestRun> failing) =>
    <String, List<String>>{
      for (final MapEntry<String, TestRun> e in failing.entries)
        e.key: <String>[
          for (final TestOutcome t in e.value.failing.take(10)) t.name,
        ],
    };
