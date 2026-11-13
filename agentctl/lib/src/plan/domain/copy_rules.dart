import 'entities/linked_note.dart';
import 'spec.dart';

const _minLength = 40;
const _quoted = 60;

final _marker = RegExp(r'^(?:[-*]|\d+\.)(?:\s+|$)');
final _wikilink = RegExp(r'\[\[.*?\]\]');
final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Lines of a note's prose repeated verbatim in the spec's other files.
List<String> copiedLineIssues(
  Plan plan,
  List<LinkedNote> notes,
  Map<String, String> bodies,
) {
  final noteLines = {for (final n in notes) n.name: proseLines(n.body)};
  final issues = <String>[];
  for (final MapEntry(key: file, value: body) in bodies.entries) {
    final fileLines = proseLines(body).toSet();
    for (final note in notes) {
      for (final line in noteLines[note.name]!) {
        if (!fileLines.contains(line)) continue;
        final head = line.length > _quoted ? line.substring(0, _quoted) : line;
        issues.add(
          '$file: a line of notes/${note.name}.md is copied here; '
          'link the note instead: "$head"',
        );
      }
    }
  }
  return issues;
}

/// Distinct normalised prose lines of [text], in order.
List<String> proseLines(String text) {
  final lines = <String>{};
  var fenced = false;
  for (final raw in text.split('\n')) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('```')) {
      fenced = !fenced;
      continue;
    }
    if (fenced) continue;
    final line = proseLine(raw);
    if (line != null) lines.add(line);
  }
  return lines.toList();
}

/// The normalised form of [raw], or null for a heading, a short line or one
/// without a letter or digit outside wikilinks.
String? proseLine(String raw) {
  final trimmed = raw.trim();
  if (trimmed.startsWith('#')) return null;
  final line = trimmed
      .replaceFirst(_marker, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (line.length < _minLength) return null;
  if (!line.replaceAll(_wikilink, '').contains(_wordChar)) return null;
  return line;
}
