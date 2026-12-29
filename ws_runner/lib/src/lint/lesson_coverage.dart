import 'package:ws_runner/src/lint/lint_rule.dart';

const int _excerptLength = 100;

List<String> lessonsDuplicatingRules(
  Iterable<LessonCovering> rules,
  Map<String, String> lessonFiles,
) {
  final List<String> hits = <String>[];
  for (final MapEntry<String, String> file in lessonFiles.entries) {
    for (final String line in _bulletLines(file.value)) {
      hits.addAll(_hitsOnLine(file.key, line, rules));
    }
  }
  return hits;
}

Iterable<String> _bulletLines(String text) =>
    text.split('\n').where((String line) => line.startsWith('- '));

List<String> _hitsOnLine(
  String file,
  String line,
  Iterable<LessonCovering> rules,
) {
  final String lower = line.toLowerCase();
  final String excerpt = line.length > _excerptLength
      ? line.substring(0, _excerptLength)
      : line;
  return <String>[
    for (final LessonCovering rule in rules)
      for (final String keyword in rule.covers)
        if (lower.contains(keyword.toLowerCase()))
          '$file: ${rule.id} covers "$keyword": $excerpt',
  ];
}

List<String> rulesWithoutCovers(Iterable<LessonCovering> rules) => <String>[
  for (final LessonCovering rule in rules)
    if (rule.covers.isEmpty) rule.id,
];
