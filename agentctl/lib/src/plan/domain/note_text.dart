import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';

/// Where the spec-reviewer finds what [step] cites: the note paths at
/// format 4, else plan.md with the step's ids and requirements.md.
String specPointer(
  Plan plan,
  Step step,
  List<LinkedNote> notes, {
  required Set<String> cited,
}) {
  const tail = 'Read them for what the step file cites, not end to end.';
  if (plan.format >= 4) {
    final paths = [
      for (final note in notesWithIds(notes, {...step.decisions, ...cited}))
        '`${note.path}`',
    ];
    final named = paths.isEmpty
        ? ''
        : 'The Decisions and acceptance examples this step cites: '
              '${paths.join(', ')}. ';
    return '$named'
        'For anything else: `${plan.requirements}` and '
        '`${plan.dir}/plan.md`. $tail';
  }
  final ids = step.decisions.isEmpty
      ? ''
      : ' (this step: ${step.decisions.join(', ')})';
  return 'Decisions: `${plan.dir}/plan.md`$ids. Requirements: '
      '`${plan.requirements}`. $tail';
}

final _idPattern = RegExp(r'^([A-Za-z]+)(\d+)');

/// The notes whose `id` is in [ids], in ascending id order.
List<LinkedNote> notesWithIds(List<LinkedNote> notes, Set<String> ids) {
  final kept = [
    for (final note in notes)
      if (note.id != null && ids.contains(note.id)) note,
  ];
  kept.sort((a, b) => _compareIds(a.id!, b.id!));
  return kept;
}

/// `### <id> · <name>` and the body of each note, blank-line separated;
/// '' when there are none.
String noteSections(List<LinkedNote> notes) => notes
    .map((note) => '### ${note.id} · ${note.name}\n\n${note.body}')
    .join('\n\n');

int _compareIds(String a, String b) {
  final ma = _idPattern.firstMatch(a);
  final mb = _idPattern.firstMatch(b);
  if (ma == null || mb == null) return a.compareTo(b);
  final letters = ma.group(1)!.compareTo(mb.group(1)!);
  if (letters != 0) return letters;
  return int.parse(ma.group(2)!).compareTo(int.parse(mb.group(2)!));
}
