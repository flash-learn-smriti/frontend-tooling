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
      final Set<String> seen = <String>{};
      for (final String test in stepPaths(ws, step, <String>[
        for (final TestSpec t in step.tests) t.file,
      ])) {
        if (!ws.exists(test)) {
          continue;
        }
        for (final RegExpMatch m in _kPackageImport.allMatches(ws.read(test))) {
          final String? dir = step.packages.contains(m.group(1))
              ? ws.packageDir(m.group(1)!)
              : null;
          if (dir == null) {
            continue;
          }
          final String lib = '$dir/lib/${m.group(2)}';
          if (!ws.exists(lib) && !listed.contains(lib) && seen.add(lib)) {
            issues.add(
              '${step.path}: tests: $test imports $lib, which does not '
              'exist and is in no files: of this or an earlier step; add '
              '$lib to files: of this or an earlier step',
            );
          }
        }
      }
    }
  }
  return issues;
}
