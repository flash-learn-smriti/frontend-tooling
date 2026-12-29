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

final Map<String, (RegExp, String)> _idPatterns = <String, (RegExp, String)>{
  'behaviour': (RegExp(r'^A\d+$'), 'A'),
  'decision': (RegExp(r'^D\d+$'), 'D'),
};

List<String> noteIssues(Plan plan, List<LinkedNote> notes) {
  final List<String> issues = <String>[];
  final Map<String, List<String>> pathsById = <String, List<String>>{};
  for (final LinkedNote note in notes) {
    issues.addAll(_noteIssues(plan, note));
    final String? id = note.id;
    if (id != null) {
      pathsById.putIfAbsent(id, () => <String>[]).add(note.path);
    }
  }
  issues.addAll(_duplicateIdIssues(plan, pathsById));
  return issues;
}

List<String> _noteIssues(Plan plan, LinkedNote note) {
  final String path = note.path;
  final String? kind = note.kind;
  return <String>[
    if (kind == null || !noteKinds.contains(kind))
      '$path: kind must be one of ${(noteKinds.toList()..sort()).join(', ')}',
    if (!note.specNote) '$path: tags: must hold spec-note',
    if (note.topic != plan.topic) '$path: topic: must be ${plan.topic}',
    ..._idIssues(path, kind, note.id),
  ];
}

List<String> _idIssues(String path, String? kind, String? id) {
  final (RegExp, String)? pattern = _idPatterns[kind];
  if (pattern == null) {
    return <String>[
      if (id != null) '$path: id: is only for a behaviour or a decision note',
    ];
  }
  if (id == null || !pattern.$1.hasMatch(id)) {
    return <String>['$path: kind: $kind needs id: ${pattern.$2}<n>'];
  }
  return const <String>[];
}

List<String> _duplicateIdIssues(
  Plan plan,
  Map<String, List<String>> pathsById,
) {
  final List<String> out = <String>[];
  for (final MapEntry<String, List<String>> entry in pathsById.entries) {
    if (entry.value.length < 2) {
      continue;
    }
    final List<String> paths = <String>[...entry.value]..sort();
    final String named =
        '${paths.sublist(0, paths.length - 1).join(', ')} and ${paths.last}';
    out.add('${plan.dir}: id ${entry.key} is declared by $named');
  }
  return out;
}
