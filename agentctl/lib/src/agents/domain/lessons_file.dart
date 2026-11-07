import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

/// The tags a brief for [role] carries, besides `general`, decided here and
/// not by a model. A test-writer brief for a `strict` step leaves `harness`
/// out because the harness section already covers it; a brief with no [tdd]
/// (a review pin) gets it.
Set<String> lessonTags(Role role, {String? tdd}) => switch (role.lessons) {
  'test-writer' => {
    'assertions',
    'async',
    if (tdd == null || tdd == 'behaviour') 'harness',
  },
  'implementer' => {'layout', 'scope', 'docs'},
  'reviewer' => {'assertions', 'scope', 'docs'},
  _ => const {},
};

final _lessonLine = RegExp(r'^- \*\*(\d{4}-\d{2}-\d{2})\*\* · (?:\[(\w+)\] )?');

/// The newest [max] lessons of [role]'s file whose tag is in [tags] or is
/// `general` (also an untagged line), newest first. A later line of the same
/// date counts as newer: the file is appended to.
String lessonsFor(
  Workspace ws,
  Role role, {
  required Set<String> tags,
  required int max,
}) {
  if (role.lessons.isEmpty) return '';
  final path = lessonsPath(role.lessons);
  if (!ws.exists(path)) return '';
  final entries = <(String date, int order, String line)>[];
  for (final line in ws.read(path).split('\n')) {
    if (!line.startsWith('- ')) continue;
    final m = _lessonLine.firstMatch(line);
    final tag = m?[2] ?? 'general';
    if (tag != 'general' && !tags.contains(tag)) continue;
    entries.add((m?[1] ?? '', entries.length, line));
  }
  entries.sort((a, b) {
    final byDate = b.$1.compareTo(a.$1);
    return byDate != 0 ? byDate : b.$2.compareTo(a.$2);
  });
  return [for (final e in entries.take(max)) e.$3].join('\n');
}
