import '../../dart_source.dart' show isGenerated;

const lineCap = 400;

/// Package-relative `lib/` path → line count.
List<String> lineCapIssues(Map<String, int> lineCounts) {
  final issues = <String>[];
  for (final MapEntry(key: path, value: lines) in lineCounts.entries) {
    if (isGenerated(path)) continue;
    if (lines > lineCap) {
      issues.add('$path: $lines lines (cap $lineCap)');
    }
  }
  return issues;
}
