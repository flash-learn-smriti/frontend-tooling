import 'package:agentctl/src/plan/domain/entities/migrated_note.dart';
import 'package:agentctl/src/plan/domain/entities/old_entry.dart';

/// Shapes [entry] of spec [topic] into its note.
MigratedNote migratedNote(String topic, OldEntry entry) {
  final stripped = _strippedTitle(entry);
  final slug = _slug(stripped);
  final title = RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(stripped)
      ? stripped
      : entry.id;
  final kind = entry.id.startsWith('A') ? 'behaviour' : 'decision';
  final lowerId = entry.id.toLowerCase();
  return MigratedNote(
    entry: entry,
    name: slug.isEmpty ? lowerId : '${lowerId}_$slug',
    title: title,
    content:
        '---\n'
        'tags:\n'
        '  - spec-note\n'
        'topic: $topic\n'
        'kind: $kind\n'
        'id: ${entry.id}\n'
        '---\n'
        '# ${entry.id} · $title\n'
        '\n'
        '${entry.text}\n',
  );
}

/// The link to [note]'s file.
String noteLink(String topic, MigratedNote note) =>
    '[[specs/$topic/notes/${note.name}|${note.entry.id} — ${note.title}]]';

String _strippedTitle(OldEntry entry) {
  var text = (entry.topic ?? entry.text)
      .replaceAllMapped(RegExp(r'\[\[(?:[^\]|]*\|)?([^\]]*)\]\]'), (m) => m[1]!)
      .replaceAll(RegExp(r'\*\*|\*|~~|`'), '')
      .replaceAll(RegExp(r'[|\[\]#^]'), '');
  if (entry.topic == null) {
    final comma = text.indexOf(',');
    if (comma >= 0) text = text.substring(0, comma);
  }
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return words.take(6).join(' ').replaceFirst(RegExp(r'[.,;:!? ]+$'), '');
}

String _slug(String title) {
  final snake = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return snake.split('_').take(6).join('_');
}
