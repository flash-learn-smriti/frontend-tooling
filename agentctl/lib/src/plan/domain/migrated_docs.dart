import 'package:agentctl/src/plan/domain/entities/migrated_note.dart';
import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/migrated_notes.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart';

String migratedPlan(String text, String topic, List<MigratedNote> notes) {
  if (notes.isEmpty) {
    return text;
  }
  final List<String> lines = text.split('\n');
  for (final MigratedNote note in notes.reversed) {
    final OldEntry entry = note.entry;
    lines.replaceRange(entry.start, entry.end, <String>[
      '- ${noteLink(topic, note)}',
    ]);
  }
  final int first = notes.first.entry.start;
  if (first >= 2 && RegExp(r'^\|[\s|:-]+\|$').hasMatch(lines[first - 1])) {
    final String header = lines[first - 2];
    if (header.startsWith('|')) {
      lines.removeRange(first - 2, first);
    }
  }
  final String doc = lines.join('\n');
  if (RegExp(r'^---\r?\n.*?\r?\n---', dotAll: true).hasMatch(doc)) {
    return setFrontmatterValue(doc, 'format', '4');
  }
  return '---\nformat: 4\n---\n$doc';
}

String migratedRequirements(
  String text,
  String topic,
  List<MigratedNote> notes,
) {
  final List<String> lines = text.split('\n');
  for (final MigratedNote note in notes.reversed) {
    final OldEntry entry = note.entry;
    final String indent = RegExp(r'^\s*').stringMatch(lines[entry.start])!;
    lines.replaceRange(entry.start, entry.end, <String>[
      '$indent- ${noteLink(topic, note)}',
    ]);
  }
  bool inDecisions = false;
  for (int i = 0; i < lines.length; i++) {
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
