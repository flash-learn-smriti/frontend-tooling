import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

Set<String> lessonTags(Role role, {String? tdd}) => switch (role.lessons) {
  'test-writer' => <String>{
    'assertions',
    'async',
    if (tdd == null || tdd == 'behaviour') 'harness',
  },
  'implementer' => <String>{'layout', 'scope', 'docs'},
  'reviewer' => <String>{'assertions', 'scope', 'docs'},
  _ => const <String>{},
};

final RegExp _lessonLine = RegExp(
  r'^- \*\*(\d{4}-\d{2}-\d{2})\*\* · (?:\[(\w+)\] )?',
);

String lessonsFor(
  Workspace ws,
  Role role, {
  required Set<String> tags,
  required int max,
}) {
  if (role.lessons.isEmpty) {
    return '';
  }
  final String path = lessonsPath(role.lessons);
  if (!ws.exists(path)) {
    return '';
  }
  return _recentLessons(ws.read(path), tags: tags, max: max);
}

String _recentLessons(
  String text, {
  required Set<String> tags,
  required int max,
}) {
  final List<(String, int, String)> entries =
      <(String date, int order, String line)>[];
  for (final String line in text.split('\n')) {
    if (!line.startsWith('- ')) {
      continue;
    }
    final RegExpMatch? m = _lessonLine.firstMatch(line);
    final String tag = m?[2] ?? 'general';
    if (tag != 'general' && !tags.contains(tag)) {
      continue;
    }
    entries.add((m?[1] ?? '', entries.length, line));
  }
  entries.sort(((String, int, String) a, (String, int, String) b) {
    final int byDate = b.$1.compareTo(a.$1);
    return byDate != 0 ? byDate : b.$2.compareTo(a.$2);
  });
  return <String>[for (final (String, int, String) e in entries.take(max)) e.$3]
      .join('\n');
}
