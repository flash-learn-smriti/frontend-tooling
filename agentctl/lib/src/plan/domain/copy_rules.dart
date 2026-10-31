import '../../spec.dart';
import 'entities/linked_note.dart';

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
  final noteLines = {for (final n in notes) n.name: _proseLines(n.body)};
  final issues = <String>[];
  for (final MapEntry(key: file, value: body) in bodies.entries) {
    final fileLines = _proseLines(body).toSet();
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
List<String> _proseLines(String text) {
  final lines = <String>{};
  var fenced = false;
  for (final raw in text.split('\n')) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('```')) {
      fenced = !fenced;
      continue;
    }
    if (fenced || trimmed.startsWith('#')) continue;
    final line = trimmed
        .replaceFirst(_marker, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (line.length < _minLength) continue;
    if (!line.replaceAll(_wikilink, '').contains(_wordChar)) continue;
    lines.add(line);
  }
  return lines.toList();
}
