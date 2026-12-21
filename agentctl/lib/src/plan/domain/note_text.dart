import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';

String specPointer(
  Plan plan,
  Step step,
  List<LinkedNote> notes, {
  required Set<String> cited,
}) {
  const String tail = 'Read them for what the step file cites, not end to end.';
  if (plan.format >= 4) {
    final List<String> paths = <String>[
      for (final LinkedNote note in notesWithIds(notes, <String>{
        ...step.decisions,
        ...cited,
      }))
        '`${note.path}`',
    ];
    final String named = paths.isEmpty
        ? ''
        : 'The Decisions and acceptance examples this step cites: '
              '${paths.join(', ')}. ';
    return '$named'
        'For anything else: `${plan.requirements}` and '
        '`${plan.dir}/plan.md`. $tail';
  }
  final String ids = step.decisions.isEmpty
      ? ''
      : ' (this step: ${step.decisions.join(', ')})';
  return 'Decisions: `${plan.dir}/plan.md`$ids. Requirements: '
      '`${plan.requirements}`. $tail';
}

final RegExp _idPattern = RegExp(r'^([A-Za-z]+)(\d+)');

List<LinkedNote> notesWithIds(List<LinkedNote> notes, Set<String> ids) {
  final List<LinkedNote> kept = <LinkedNote>[
    for (final LinkedNote note in notes)
      if (note.id != null && ids.contains(note.id)) note,
  ]..sort((LinkedNote a, LinkedNote b) => _compareIds(a.id!, b.id!));
  return kept;
}

String noteSections(List<LinkedNote> notes) => notes
    .map((LinkedNote note) => '### ${note.id} · ${note.name}\n\n${note.body}')
    .join('\n\n');

int _compareIds(String a, String b) {
  final RegExpMatch? ma = _idPattern.firstMatch(a);
  final RegExpMatch? mb = _idPattern.firstMatch(b);
  if (ma == null || mb == null) {
    return a.compareTo(b);
  }
  final int letters = ma.group(1)!.compareTo(mb.group(1)!);
  if (letters != 0) {
    return letters;
  }
  return int.parse(ma.group(2)!).compareTo(int.parse(mb.group(2)!));
}
