import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

List<String> noteLinkIssues(
  Plan plan,
  List<LinkedNote> notes,
  Map<String, String> bodies,
) {
  final Set<String> names = <String>{for (final LinkedNote n in notes) n.name};
  final List<String> issues = <String>[];
  for (final MapEntry<String, String>(key: String file, value: String body)
      in bodies.entries) {
    for (final String name in linkedNotes(body, plan.topic)) {
      if (!names.contains(name)) {
        issues.add(
          '$file: [[specs/${plan.topic}/notes/$name]] resolves to no note',
        );
      }
    }
  }
  Set<String> linksOf(String path) => <String>{
    ...linkedNotes(bodies[path] ?? '', plan.topic),
  };
  final Map<String, (Set<String>, String)> required =
      <String, (Set<String>, String)>{
        'behaviour': (linksOf(plan.requirements), 'requirements.md'),
        'decision': (linksOf('${plan.dir}/plan.md'), 'plan.md'),
      };
  for (final LinkedNote n in notes) {
    final (Set<String>, String)? rule = required[n.kind];
    if (rule != null && !rule.$1.contains(n.name)) {
      issues.add(
        '${plan.dir}: notes/${n.name}.md (${n.id}) is linked from nowhere '
        'in ${rule.$2}',
      );
    }
  }
  return issues;
}
