import 'package:ws_runner/src/lint/lint_rule.dart';

const int _excerptLength = 100;

List<String> lessonsDuplicatingRules(
  Iterable<LessonCovering> rules,
  Map<String, String> lessonFiles,
) {
  final List<String> hits = <String>[];
  for (final MapEntry<String, String> file in lessonFiles.entries) {
    for (final String line in file.value.split('\n')) {
      if (!line.startsWith('- ')) {
        continue;
      }
      final String lower = line.toLowerCase();
      for (final LessonCovering rule in rules) {
        for (final String keyword in rule.covers) {
          if (lower.contains(keyword.toLowerCase())) {
            final String excerpt = line.length > _excerptLength
                ? line.substring(0, _excerptLength)
                : line;
            hits.add('${file.key}: ${rule.id} covers "$keyword": $excerpt');
          }
        }
      }
    }
  }
  return hits;
}

List<String> rulesWithoutCovers(Iterable<LessonCovering> rules) => <String>[
  for (final LessonCovering rule in rules)
    if (rule.covers.isEmpty) rule.id,
];
