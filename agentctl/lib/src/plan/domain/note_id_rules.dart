import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

List<String> noteIdIssues(Workspace ws, Plan plan, List<LinkedNote> notes) {
  Set<String> declared(String kind) => <String>{
    for (final LinkedNote n in notes)
      if (n.kind == kind && n.id != null) n.id!,
  };
  final Set<String> decisions = declared('decision');
  final Set<String> behaviours = declared('behaviour');
  int number(String id) => int.parse(id.substring(1));
  final List<String> issues = <String>[];
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      if (!ws.exists(step.path)) {
        continue;
      }
      for (final String d in step.decisions) {
        if (!decisions.contains(d)) {
          issues.add(
            '${step.path}: decision $d has no note under '
            'specs/${plan.topic}/notes/',
          );
        }
      }
      final List<String> cited = citedExamples(ws.read(step.path)).toList()
        ..sort((String a, String b) => number(a).compareTo(number(b)));
      for (final String a in cited) {
        if (!behaviours.contains(a)) {
          issues.add(
            '${step.path}: cites $a, which no behaviour note of this spec '
            'declares',
          );
        }
      }
    }
  }
  return issues;
}
