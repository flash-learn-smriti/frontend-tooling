import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';

const int _minLength = 40;
const int _quoted = 60;

final RegExp _marker = RegExp(r'^(?:[-*]|\d+\.)(?:\s+|$)');
final RegExp _heading = RegExp(r'^#+(?:\s|$)');
final RegExp _wikilink = RegExp(r'\[\[.*?\]\]');
final RegExp _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

List<String> copiedLineIssues(
  Plan plan,
  List<LinkedNote> notes,
  Map<String, String> bodies,
) {
  final Map<String, List<String>> noteLines = <String, List<String>>{
    for (final LinkedNote n in notes) n.name: proseLines(n.body),
  };
  final List<String> issues = <String>[];
  for (final MapEntry<String, String>(key: String file, value: String body)
      in bodies.entries) {
    issues.addAll(_copiedInFile(file, body, notes, noteLines));
  }
  return issues;
}

List<String> _copiedInFile(
  String file,
  String body,
  List<LinkedNote> notes,
  Map<String, List<String>> noteLines,
) {
  final Set<String> fileLines = proseLines(body).toSet();
  final List<String> issues = <String>[];
  for (final LinkedNote note in notes) {
    for (final String line in noteLines[note.name]!) {
      if (fileLines.contains(line)) {
        issues.add(_copiedIssue(file, note.name, line));
      }
    }
  }
  return issues;
}

String _copiedIssue(String file, String noteName, String line) {
  final String head = line.length > _quoted ? line.substring(0, _quoted) : line;
  return '$file: a line of notes/$noteName.md is copied here; '
      'link the note instead: "$head"';
}

List<String> proseLines(String text) {
  final Set<String> lines = <String>{};
  bool fenced = false;
  for (final String raw in text.split('\n')) {
    final String trimmed = raw.trim();
    if (trimmed.startsWith('```')) {
      fenced = !fenced;
      continue;
    }
    if (fenced) {
      continue;
    }
    final String? line = proseLine(raw);
    if (line != null) {
      lines.add(line);
    }
  }
  return lines.toList();
}

String? proseLine(String raw) {
  final String trimmed = raw.trim();
  if (_heading.hasMatch(trimmed)) {
    return null;
  }
  final String line = trimmed
      .replaceFirst(_marker, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (line.length < _minLength) {
    return null;
  }
  if (!line.replaceAll(_wikilink, '').contains(_wordChar)) {
    return null;
  }
  return line;
}
