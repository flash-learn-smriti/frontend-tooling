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
  final Set<String> ids = _stepIds(plan);
  final Set<String> known = knownRuleIds(ws);
  final List<String> out = <String>[];
  for (final CarriedDiagnostic c in step.carries) {
    out.addAll(_entryIssues(c, step, ids, known));
  }
  return out;
}

Set<String> _stepIds(Plan plan) {
  return <String>{
    for (final Chain c in plan.chains)
      for (final Step s in c.steps) s.id,
  };
}

List<String> _entryIssues(
  CarriedDiagnostic c,
  Step step,
  Set<String> ids,
  Set<String> known,
) {
  if (c.rule.isEmpty || c.file.isEmpty || c.clearedBy.isEmpty) {
    final String message =
        'carries: entry needs rule, file and cleared_by '
        '(rule "${c.rule}", file "${c.file}", cleared_by "${c.clearedBy}")';
    return <String>[message];
  }
  return <String>[
    if (!known.contains(c.rule))
      'carries: rule "${c.rule}" is not an analyzer or custom lint id',
    ..._clearedByIssues(c, step, ids),
  ];
}

List<String> _clearedByIssues(CarriedDiagnostic c, Step step, Set<String> ids) {
  if (!ids.contains(c.clearedBy)) {
    return <String>[
      'carries: cleared_by ${c.clearedBy} is not a step of this topic',
    ];
  }
  if (c.clearedBy.compareTo(step.id) <= 0) {
    final String message =
        'carries: cleared_by ${c.clearedBy} must be a later step than '
        '${step.id}';
    return <String>[message];
  }
  return const <String>[];
}
