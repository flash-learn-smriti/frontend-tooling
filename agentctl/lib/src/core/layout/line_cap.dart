import '../../dart_source.dart' show isGenerated;

const lineCap = 400;

const lineCapAllowlist = <String>{
  'lib/src/orchestrator/run_chain.dart',
  'lib/src/orchestrator/github.dart',
  'lib/src/orchestrator/feature.dart',
  'lib/src/commands/orchestrator_gates.dart',
  'lib/src/orchestrator/entry.dart',
  'lib/src/commands/plan_check.dart',
  'lib/src/orchestrator/claude.dart',
  'lib/agentctl.dart',
  'lib/src/orchestrator/briefs.dart',
  'lib/src/orchestrator/repo.dart',
  'lib/src/config.dart',
};

/// Package-relative `lib/` path → line count.
List<String> lineCapIssues(
  Map<String, int> lineCounts, {
  Set<String> allowlist = lineCapAllowlist,
}) {
  final issues = <String>[];
  for (final MapEntry(key: path, value: lines) in lineCounts.entries) {
    if (isGenerated(path)) continue;
    if (lines > lineCap && !allowlist.contains(path)) {
      issues.add('$path: $lines lines (cap $lineCap)');
    }
  }
  for (final path in allowlist) {
    final lines = lineCounts[path];
    if (lines == null || lines <= lineCap) {
      issues.add('$path: stale allowlist entry');
    }
  }
  return issues;
}
