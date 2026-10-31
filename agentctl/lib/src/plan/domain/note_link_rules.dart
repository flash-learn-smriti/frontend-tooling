import '../../spec.dart';
import 'entities/linked_note.dart';
import 'spec_text.dart';

/// Note links of the spec that resolve to no file, and behaviour or
/// decision notes that nothing links.
List<String> noteLinkIssues(
  Plan plan,
  List<LinkedNote> notes,
  Map<String, String> bodies,
) {
  final names = {for (final n in notes) n.name};
  final issues = <String>[];
  for (final MapEntry(key: file, value: body) in bodies.entries) {
    for (final name in linkedNotes(body, plan.topic)) {
      if (!names.contains(name)) {
        issues.add(
          '$file: [[specs/${plan.topic}/notes/$name]] resolves to no note',
        );
      }
    }
  }
  Set<String> linksOf(String path) => {
    ...linkedNotes(bodies[path] ?? '', plan.topic),
  };
  final required = {
    'behaviour': (linksOf(plan.requirements), 'requirements.md'),
    'decision': (linksOf('${plan.dir}/plan.md'), 'plan.md'),
  };
  for (final n in notes) {
    final rule = required[n.kind];
    if (rule != null && !rule.$1.contains(n.name)) {
      issues.add(
        '${plan.dir}: notes/${n.name}.md (${n.id}) is linked from nowhere '
        'in ${rule.$2}',
      );
    }
  }
  return issues;
}
