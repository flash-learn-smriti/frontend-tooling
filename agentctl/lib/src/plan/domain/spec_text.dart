library;

final RegExp decisionRowPattern = RegExp(r'^\|\s*\**(D\d+)\**\s*\|');

final RegExp acceptanceBulletPattern = RegExp(r'^\s*[-*]\s*\**(A\d+)\**');

String decisionRows(String planDoc, Iterable<String> ids) {
  final Set<String> wanted = ids.toSet();
  if (wanted.isEmpty) {
    return '';
  }
  final List<String> rows = <String>[
    for (final String line in planDoc.split('\n'))
      if (decisionRowPattern.firstMatch(line) case final RegExpMatch m?
          when wanted.contains(m[1]))
        line,
  ];
  if (rows.isEmpty) {
    return '';
  }
  return <String>[
    '| # | Topic | Decision |',
    '| --- | --- | --- |',
    ...rows,
  ].join('\n');
}

Set<String> citedExamples(String text) => <String>{
  for (final RegExpMatch m in RegExp(r'\bA(\d+)\b').allMatches(text))
    'A${m[1]}',
};

List<String> linkedNotes(String text, String topic) {
  final RegExp link = RegExp(
    '\\[\\[specs/${RegExp.escape(topic)}/notes/([a-z0-9_-]+)'
    r'(?:\\?[#|][^\]]*)?\]\]',
  );
  return <String>{for (final RegExpMatch m in link.allMatches(text)) m[1]!}
      .toList();
}

String acceptanceLines(String requirements, Set<String> ids) {
  final RegExp item = RegExp(r'^\s*[-*]\s');
  final List<String> out = <String>[];
  final List<String> lines = requirements.split('\n');
  for (int i = 0; i < lines.length; i++) {
    final RegExpMatch? m = acceptanceBulletPattern.firstMatch(lines[i]);
    if (m == null || !ids.contains(m[1])) {
      continue;
    }
    final List<String> example = <String>[lines[i].trimRight()];
    for (int j = i + 1; j < lines.length; j++) {
      final String next = lines[j];
      if (next.trim().isEmpty || next.startsWith('#') || item.hasMatch(next)) {
        break;
      }
      example.add(next.trimRight());
    }
    out.add(example.join('\n').trim());
  }
  return out.join('\n');
}

String sections(List<(String, String)> parts) => <String>[
  for (final (String title, String body) in parts)
    if (body.trim().isNotEmpty)
      if (title.isEmpty) body.trim() else '## $title\n\n${body.trim()}',
].join('\n\n');

String fenced(String text, [String lang = '']) =>
    '```$lang\n${text.trim()}\n```';

String? markdownSection(String text, String heading) {
  final List<String> lines = text.split('\n');
  final RegExp head = RegExp(r'^(#{1,6})\s+(.*?)\s*#*\s*$');
  for (int i = 0; i < lines.length; i++) {
    final RegExpMatch? m = head.firstMatch(lines[i]);
    if (m == null || m[2] != heading) {
      continue;
    }
    final int level = m[1]!.length;
    int end = lines.length;
    for (int j = i + 1; j < lines.length; j++) {
      final RegExpMatch? n = head.firstMatch(lines[j]);
      if (n != null && n[1]!.length <= level) {
        end = j;
        break;
      }
    }
    return lines.sublist(i, end).join('\n').trim();
  }
  return null;
}
