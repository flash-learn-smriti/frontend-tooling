import 'package:agentctl/src/plan/domain/known_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

List<String> carriesIssues(Workspace ws, Plan plan, Step step) {
  final Object? raw = step.fields['carries'];
  if (raw == null) {
    return const <String>[];
  }
  if (raw is! List || raw.any((Object? e) => e is! Map)) {
    return const <String>[
      'carries: must be a list of {rule, file, cleared_by}',
    ];
  }
  final Set<String> ids = <String>{
    for (final Chain c in plan.chains)
      for (final Step s in c.steps) s.id,
  };
  final Set<String> known = knownRuleIds(ws);
  final List<String> out = <String>[];
  for (final CarriedDiagnostic c in step.carries) {
    if (c.rule.isEmpty || c.file.isEmpty || c.clearedBy.isEmpty) {
      out.add(
        'carries: entry needs rule, file and cleared_by '
        '(rule "${c.rule}", file "${c.file}", cleared_by "${c.clearedBy}")',
      );
      continue;
    }
    if (!known.contains(c.rule)) {
      out.add('carries: rule "${c.rule}" is not an analyzer or custom lint id');
    }
    if (!ids.contains(c.clearedBy)) {
      out.add('carries: cleared_by ${c.clearedBy} is not a step of this topic');
    } else if (c.clearedBy.compareTo(step.id) <= 0) {
      out.add(
        'carries: cleared_by ${c.clearedBy} must be a later step than '
        '${step.id}',
      );
    }
  }
  return out;
}
