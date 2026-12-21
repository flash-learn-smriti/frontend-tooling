import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';

const Set<String> noteKinds = <String>{
  'behaviour',
  'component',
  'decision',
  'entity',
  'rule',
  'term',
};

List<String> noteIssues(Plan plan, List<LinkedNote> notes) {
  final Map<String, (RegExp, String)> idPatterns = <String, (RegExp, String)>{
    'behaviour': (RegExp(r'^A\d+$'), 'A'),
    'decision': (RegExp(r'^D\d+$'), 'D'),
  };
  final List<String> issues = <String>[];
  final Map<String, List<String>> pathsById = <String, List<String>>{};
  for (final LinkedNote note in notes) {
    final String path = note.path;
    final String? kind = note.kind;
    final String? id = note.id;
    if (kind == null || !noteKinds.contains(kind)) {
      final String allowed = (noteKinds.toList()..sort()).join(', ');
      issues.add('$path: kind must be one of $allowed');
    }
    if (!note.specNote) {
      issues.add('$path: tags: must hold spec-note');
    }
    if (note.topic != plan.topic) {
      issues.add('$path: topic: must be ${plan.topic}');
    }
    final (RegExp, String)? pattern = idPatterns[kind];
    if (pattern != null) {
      if (id == null || !pattern.$1.hasMatch(id)) {
        issues.add('$path: kind: $kind needs id: ${pattern.$2}<n>');
      }
    } else if (id != null) {
      issues.add('$path: id: is only for a behaviour or a decision note');
    }
    if (id != null) {
      pathsById.putIfAbsent(id, () => <String>[]).add(path);
    }
  }
  for (final MapEntry<String, List<String>> entry in pathsById.entries) {
    if (entry.value.length < 2) {
      continue;
    }
    final List<String> paths = <String>[...entry.value]..sort();
    final String named =
        '${paths.sublist(0, paths.length - 1).join(', ')} and ${paths.last}';
    issues.add('${plan.dir}: id ${entry.key} is declared by $named');
  }
  return issues;
}
