import 'package:agentctl/src/plan/domain/entities/migrated_note.dart';
import 'package:agentctl/src/plan/domain/migrated_notes.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart';

/// [text] with each row of [notes] replaced by its link line, the emptied
/// table's header dropped, and `format: 4` declared.
String migratedPlan(String text, String topic, List<MigratedNote> notes) {
  if (notes.isEmpty) return text;
  final lines = text.split('\n');
  for (final note in notes.reversed) {
    final entry = note.entry;
    lines.replaceRange(entry.start, entry.end, ['- ${noteLink(topic, note)}']);
  }
  final first = notes.first.entry.start;
  if (first >= 2 && RegExp(r'^\|[\s|:-]+\|$').hasMatch(lines[first - 1])) {
    final header = lines[first - 2];
    if (header.startsWith('|')) lines.removeRange(first - 2, first);
  }
  final doc = lines.join('\n');
  if (RegExp(r'^---\r?\n.*?\r?\n---', dotAll: true).hasMatch(doc)) {
    return setFrontmatterValue(doc, 'format', '4');
  }
  return '---\nformat: 4\n---\n$doc';
}

/// [text] with each bullet of [notes] replaced by its link, and the Decisions
/// sentence under `## Decisions` naming the list of links.
String migratedRequirements(
  String text,
  String topic,
  List<MigratedNote> notes,
) {
  final lines = text.split('\n');
  for (final note in notes.reversed) {
    final entry = note.entry;
    final indent = RegExp(r'^\s*').stringMatch(lines[entry.start])!;
    lines.replaceRange(entry.start, entry.end, [
      '$indent- ${noteLink(topic, note)}',
    ]);
  }
  var inDecisions = false;
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].startsWith('## ')) {
      inDecisions = lines[i].trimRight() == '## Decisions';
    } else if (inDecisions) {
      lines[i] = lines[i].replaceAll(
        '**Decisions** table in',
        '**Decisions** list of links in',
      );
    }
  }
  return lines.join('\n');
}
