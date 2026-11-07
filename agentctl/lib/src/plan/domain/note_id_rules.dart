import '../../workspace/domain/workspace.dart';
import 'entities/linked_note.dart';
import 'spec.dart';
import 'spec_text.dart';

/// Ids a step names in `decisions:` or cites in its file that no note of
/// the spec declares.
List<String> noteIdIssues(Workspace ws, Plan plan, List<LinkedNote> notes) {
  Set<String> declared(String kind) => {
    for (final n in notes)
      if (n.kind == kind && n.id != null) n.id!,
  };
  final decisions = declared('decision');
  final behaviours = declared('behaviour');
  int number(String id) => int.parse(id.substring(1));
  final issues = <String>[];
  for (final chain in plan.chains) {
    for (final step in chain.steps) {
      if (!ws.exists(step.path)) continue;
      for (final d in step.decisions) {
        if (!decisions.contains(d)) {
          issues.add(
            '${step.path}: decision $d has no note under '
            'specs/${plan.topic}/notes/',
          );
        }
      }
      final cited = citedExamples(ws.read(step.path)).toList()
        ..sort((a, b) => number(a).compareTo(number(b)));
      for (final a in cited) {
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
