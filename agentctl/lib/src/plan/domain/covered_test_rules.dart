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
      final List<String> own = _ownTestPaths(ws, step);
      if (!done.contains(step.id) && !step.isHuman) {
        issues.addAll(_coveredByEarlierIssues(ws, step, own, earlier));
      }
      earlier.addAll(own);
    }
  }
  return issues;
}

List<String> _ownTestPaths(Workspace ws, Step step) =>
    stepPaths(ws, step, <String>[for (final TestSpec t in step.tests) t.file]);

List<String> _coveredByEarlierIssues(
  Workspace ws,
  Step step,
  List<String> own,
  Set<String> earlier,
) {
  final List<String> issues = <String>[];
  for (final String lib in stepPaths(ws, step, step.files)) {
    final String? mirror = _mirrorOf(lib);
    if (mirror != null && _isCoveredByEarlier(lib, mirror, own, earlier)) {
      issues.add(
        '${step.path}: files: $lib is covered by $mirror from an '
        'earlier step; list $mirror in tests:',
      );
    }
  }
  return issues;
}

bool _isCoveredByEarlier(
  String lib,
  String mirror,
  List<String> own,
  Set<String> earlier,
) {
  return earlier.contains(mirror) &&
      !own.contains(mirror) &&
      !own.any((String t) => _isBoundaryOf(t, lib));
}
