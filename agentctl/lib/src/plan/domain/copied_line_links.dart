import 'copy_rules.dart';
import 'entities/linked_note.dart';

final _lead = RegExp(r'^(\s*)((?:[-*]|\d+\.)\s)?');

/// [body] with each line repeating a prose line of a note replaced by a link.
String linkCopiedLines(String body, String topic, List<LinkedNote> notes) {
  final sets = [for (final n in notes) proseLines(n.body).toSet()];
  final out = <String>[];
  var fenced = false;
  for (final raw in body.split('\n')) {
    if (raw.trim().startsWith('```')) {
      fenced = !fenced;
      out.add(raw);
      continue;
    }
    final line = fenced ? null : proseLine(raw);
    final at = line == null ? -1 : sets.indexWhere((s) => s.contains(line));
    if (at < 0) {
      out.add(raw);
      continue;
    }
    final note = notes[at];
    final lead = _lead.firstMatch(raw)!;
    final marker = lead.group(2) == null
        ? ''
        : '${lead.group(2)!.trimRight()} ';
    out.add(
      '${lead.group(1)}$marker[[specs/$topic/notes/${note.name}|${_label(note)}]]',
    );
  }
  return out.join('\n');
}

String _label(LinkedNote note) {
  for (final line in note.body.split('\n')) {
    if (line.startsWith('# ')) {
      return line.substring(2).replaceAll(' · ', ' — ');
    }
  }
  return note.name;
}
