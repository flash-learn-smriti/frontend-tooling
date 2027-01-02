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

String failureReport(Map<String, TestRun> failing) => tail(
  <String>[
    for (final MapEntry<String, TestRun>(key: String dir, value: TestRun run)
        in failing.entries)
      ..._runLines(dir, run),
  ].map((String line) => '$line\n').join(),
  120,
);

List<String> _runLines(String dir, TestRun run) {
  final List<String> lines = <String>[
    '$dir: ${run.compiled ? '${run.failing.length} failing' : 'does not compile'}',
  ];
  if (run.failing.isEmpty || !run.compiled) {
    return <String>[...lines, tail(run.rawTail, 30)];
  }
  return <String>[
    ...lines,
    for (final TestOutcome t in run.failing) ...<String>[
      '  ${t.name}',
      if (t.errors.isNotEmpty) '    ${t.errors.first.split('\n').first}',
    ],
  ];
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

bool testsAgentctl(Workspace ws) =>
    ws.members().contains(agentctlDir) && ws.exists('$agentctlDir/test');
