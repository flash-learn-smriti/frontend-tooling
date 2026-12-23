import 'package:agentctl/src/plan/domain/postcondition_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

String? _mirrorOf(String lib) {
  final int at = lib.indexOf('/lib/');
  if (at < 0 || !lib.endsWith('.dart')) {
    return null;
  }
  final String rest = lib.substring(at + 5, lib.length - '.dart'.length);
  return '${lib.substring(0, at)}/test/${rest}_test.dart';
}

bool _isBoundaryOf(String test, String lib) {
  final int at = lib.indexOf('/lib/');
  return at >= 0 && test.startsWith('${lib.substring(0, at)}/test/boundary/');
}

List<String> stepPaths(Workspace ws, Step step, Iterable<String> entries) {
  final List<String> dirs = <String>[
    for (final String name in step.packages)
      if (ws.packageDir(name) case final String dir) dir,
  ];
  return <String>[
    for (final String e in entries)
      if (resolveStepPath(e, dirs) case final String path) path,
  ];
}

List<String> coveredTestIssues(
  Workspace ws,
  Plan plan, {
  Set<String> done = const <String>{},
}) {
  final List<String> issues = <String>[];
  final Set<String> earlier = <String>{};
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      final List<String> own = stepPaths(ws, step, <String>[
        for (final TestSpec t in step.tests) t.file,
      ]);
      if (!done.contains(step.id) && !step.isHuman) {
        for (final String lib in stepPaths(ws, step, step.files)) {
          final String? mirror = _mirrorOf(lib);
          if (mirror != null &&
              earlier.contains(mirror) &&
              !own.contains(mirror) &&
              !own.any((String t) => _isBoundaryOf(t, lib))) {
            issues.add(
              '${step.path}: files: $lib is covered by $mirror from an '
              'earlier step; list $mirror in tests:',
            );
          }
        }
      }
      earlier.addAll(own);
    }
  }
  return issues;
}
