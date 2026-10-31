/// Pure markdown and spec-extraction helpers the brief builders share.
library;

/// A Decisions table row; group 1 is its id (`D3`).
final decisionRowPattern = RegExp(r'^\|\s*\**(D\d+)\**\s*\|');

/// An acceptance-example bullet; group 1 is its id (`A3`).
final acceptanceBulletPattern = RegExp(r'^\s*[-*]\s*\**(A\d+)\**');

/// Rows of plan.md's Decisions table whose id is in [ids], with its header.
String decisionRows(String planDoc, Iterable<String> ids) {
  final wanted = ids.toSet();
  if (wanted.isEmpty) return '';
  final rows = [
    for (final line in planDoc.split('\n'))
      if (decisionRowPattern.firstMatch(line) case final m?
          when wanted.contains(m[1]))
        line,
  ];
  if (rows.isEmpty) return '';
  return [
    '| # | Topic | Decision |',
    '| --- | --- | --- |',
    ...rows,
  ].join('\n');
}

/// Acceptance-example ids (`A3`) cited anywhere in [text].
Set<String> citedExamples(String text) => {
  for (final m in RegExp(r'\bA(\d+)\b').allMatches(text)) 'A${m[1]}',
};

/// Distinct note names linked under `specs/<topic>/notes/` in [text], in order
/// of first appearance.
List<String> linkedNotes(String text, String topic) {
  final link = RegExp(
    '\\[\\[specs/${RegExp.escape(topic)}/notes/([a-z0-9_-]+)'
    r'(?:\\?[#|][^\]]*)?\]\]',
  );
  return {for (final m in link.allMatches(text)) m[1]!}.toList();
}

/// The requirements.md lines defining the examples in [ids], each with the
/// continuation lines up to a blank line, heading or the next list item.
String acceptanceLines(String requirements, Set<String> ids) {
  final item = RegExp(r'^\s*[-*]\s');
  final out = <String>[];
  final lines = requirements.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final m = acceptanceBulletPattern.firstMatch(lines[i]);
    if (m == null || !ids.contains(m[1])) continue;
    final example = [lines[i].trimRight()];
    for (var j = i + 1; j < lines.length; j++) {
      final next = lines[j];
      if (next.trim().isEmpty || next.startsWith('#') || item.hasMatch(next)) {
        break;
      }
      example.add(next.trimRight());
    }
    out.add(example.join('\n').trim());
  }
  return out.join('\n');
}

/// Markdown sections, dropping empty ones.
String sections(List<(String, String)> parts) => [
  for (final (title, body) in parts)
    if (body.trim().isNotEmpty)
      title.isEmpty ? body.trim() : '## $title\n\n${body.trim()}',
].join('\n\n');

String fenced(String text, [String lang = '']) =>
    '```$lang\n${text.trim()}\n```';

/// The part of markdown [text] under the heading titled [heading], up to the
/// next heading of its level or above; null when there is none.
String? markdownSection(String text, String heading) {
  final lines = text.split('\n');
  final head = RegExp(r'^(#{1,6})\s+(.*?)\s*#*\s*$');
  for (var i = 0; i < lines.length; i++) {
    final m = head.firstMatch(lines[i]);
    if (m == null || m[2] != heading) continue;
    final level = m[1]!.length;
    var end = lines.length;
    for (var j = i + 1; j < lines.length; j++) {
      final n = head.firstMatch(lines[j]);
      if (n != null && n[1]!.length <= level) {
        end = j;
        break;
      }
    }
    return lines.sublist(i, end).join('\n').trim();
  }
  return null;
}
