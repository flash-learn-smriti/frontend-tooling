import 'package:agentctl/src/plan/domain/copy_rules.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';

final RegExp _lead = RegExp(r'^(\s*)((?:[-*]|\d+\.)\s)?');

String linkCopiedLines(String body, String topic, List<LinkedNote> notes) {
  final List<Set<String>> sets = <Set<String>>[
    for (final LinkedNote n in notes) proseLines(n.body).toSet(),
  ];
  final List<String> out = <String>[];
  bool fenced = false;
  for (final String raw in body.split('\n')) {
    if (raw.trim().startsWith('```')) {
      fenced = !fenced;
      out.add(raw);
      continue;
    }
    final String? line = fenced ? null : proseLine(raw);
    final int at = line == null
        ? -1
        : sets.indexWhere((Set<String> s) => s.contains(line));
    if (at < 0) {
      out.add(raw);
      continue;
    }
    final LinkedNote note = notes[at];
    final RegExpMatch lead = _lead.firstMatch(raw)!;
    final String marker = lead.group(2) == null
        ? ''
        : '${lead.group(2)!.trimRight()} ';
    out.add(
      '${lead.group(1)}$marker[[specs/$topic/notes/${note.name}|${_label(note)}]]',
    );
  }
  return out.join('\n');
}

String _label(LinkedNote note) {
  for (final String line in note.body.split('\n')) {
    if (line.startsWith('# ')) {
      return line.substring(2).replaceAll(' · ', ' — ');
    }
  }
  return note.name;
}
