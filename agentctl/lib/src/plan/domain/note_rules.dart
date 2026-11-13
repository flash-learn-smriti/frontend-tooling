import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';

/// The six kinds a spec note may declare.
const noteKinds = {
  'behaviour',
  'component',
  'decision',
  'entity',
  'rule',
  'term',
};

/// Frontmatter problems of [notes]: tags, topic, kind, id shape, id clashes.
List<String> noteIssues(Plan plan, List<LinkedNote> notes) {
  final idPatterns = {
    'behaviour': (RegExp(r'^A\d+$'), 'A'),
    'decision': (RegExp(r'^D\d+$'), 'D'),
  };
  final issues = <String>[];
  final pathsById = <String, List<String>>{};
  for (final note in notes) {
    final path = note.path;
    final kind = note.kind;
    final id = note.id;
    if (kind == null || !noteKinds.contains(kind)) {
      final allowed = (noteKinds.toList()..sort()).join(', ');
      issues.add('$path: kind must be one of $allowed');
    }
    if (!note.specNote) issues.add('$path: tags: must hold spec-note');
    if (note.topic != plan.topic) {
      issues.add('$path: topic: must be ${plan.topic}');
    }
    final pattern = idPatterns[kind];
    if (pattern != null) {
      if (id == null || !pattern.$1.hasMatch(id)) {
        issues.add('$path: kind: $kind needs id: ${pattern.$2}<n>');
      }
    } else if (id != null) {
      issues.add('$path: id: is only for a behaviour or a decision note');
    }
    if (id != null) pathsById.putIfAbsent(id, () => []).add(path);
  }
  for (final entry in pathsById.entries) {
    if (entry.value.length < 2) continue;
    final paths = [...entry.value]..sort();
    final named =
        '${paths.sublist(0, paths.length - 1).join(', ')} and ${paths.last}';
    issues.add('${plan.dir}: id ${entry.key} is declared by $named');
  }
  return issues;
}
