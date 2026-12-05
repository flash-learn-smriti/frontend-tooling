import 'package:agentctl/src/core/dart_source.dart' show isGenerated;

const int lineCap = 400;

List<String> lineCapIssues(Map<String, int> lineCounts) {
  final List<String> issues = <String>[];
  for (final MapEntry<String, int>(key: String path, value: int lines)
      in lineCounts.entries) {
    if (isGenerated(path)) {
      continue;
    }
    if (lines > lineCap) {
      issues.add('$path: $lines lines (cap $lineCap)');
    }
  }
  return issues;
}
