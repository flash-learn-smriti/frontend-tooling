import 'package:agentctl/src/plan/domain/covered_test_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _kPackageImport = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:([^/'"]+)/([^'"]+\.dart)['"]''',
  multiLine: true,
);

List<String> testImportIssues(
  Workspace ws,
  Plan plan, {
  Set<String> done = const <String>{},
}) {
  final List<String> issues = <String>[];
  final Set<String> listed = <String>{};
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      listed.addAll(stepPaths(ws, step, step.files));
      if (done.contains(step.id) || step.isHuman) {
        continue;
      }
      issues.addAll(_stepImportIssues(ws, step, listed));
    }
  }
  return issues;
}

List<String> _stepImportIssues(Workspace ws, Step step, Set<String> listed) {
  final List<String> issues = <String>[];
  final Set<String> seen = <String>{};
  for (final (String, String) test in _existingTestTexts(ws, step)) {
    for (final RegExpMatch m in _kPackageImport.allMatches(test.$2)) {
      final String? lib = _importedLib(ws, step, m);
      if (lib == null ||
          ws.exists(lib) ||
          listed.contains(lib) ||
          !seen.add(lib)) {
        continue;
      }
      issues.add(
        '${step.path}: tests: ${test.$1} imports $lib, which does not '
        'exist and is in no files: of this or an earlier step; add '
        '$lib to files: of this or an earlier step',
      );
    }
  }
  return issues;
}

List<(String, String)> _existingTestTexts(Workspace ws, Step step) =>
    <(String, String)>[
      for (final String test in _testPaths(ws, step))
        if (ws.exists(test)) (test, ws.read(test)),
    ];

List<String> _testPaths(Workspace ws, Step step) =>
    stepPaths(ws, step, <String>[for (final TestSpec t in step.tests) t.file]);

String? _importedLib(Workspace ws, Step step, RegExpMatch m) {
  final String? dir = step.packages.contains(m.group(1))
      ? ws.packageDir(m.group(1)!)
      : null;
  if (dir == null) {
    return null;
  }
  return '$dir/lib/${m.group(2)}';
}
