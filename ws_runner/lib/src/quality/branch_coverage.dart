import 'package:ws_runner/src/quality/context.dart';

void checkBranchCoverage(QualityContext context) {
  const String rule = 'branch-coverage';
  final Object? rawBranches = context.evidence['branches'];
  if (rawBranches is! Map) {
    context.unavailable(rule, 'Missing or invalid branches evidence.');
    return;
  }

  final Object? rawChangedLines = context.evidence['changedLines'];
  if (context.evidence.containsKey('changedLines') && rawChangedLines is! Map) {
    context.unavailable(rule, 'Invalid changedLines evidence.');
    return;
  }

  final Map<String, Map<String, List<int>>> branches =
      <String, Map<String, List<int>>>{};
  for (final MapEntry<dynamic, dynamic> entry in rawBranches.entries) {
    if (entry.key is! String || entry.value is! Map) {
      context.unavailable(rule, 'Invalid branches evidence.');
      return;
    }
    final Map<String, List<int>> fileBranches = <String, List<int>>{};
    for (final MapEntry<Object?, Object?> lineEntry
        in (entry.value as Map<Object?, Object?>).entries) {
      final Object? rawHits = lineEntry.value;
      if (lineEntry.key is! String ||
          rawHits is! List ||
          rawHits.isEmpty ||
          rawHits.any((Object? hit) => hit is! int || hit < 0)) {
        context.unavailable(rule, 'Invalid branch hit counts.');
        return;
      }
      fileBranches[lineEntry.key.toString()] = rawHits.cast<int>();
    }
    branches[entry.key as String] = fileBranches;
  }

  final Map<String, Set<int>> changedLines = <String, Set<int>>{};
  if (rawChangedLines is Map) {
    for (final MapEntry<dynamic, dynamic> entry in rawChangedLines.entries) {
      final Object? rawLines = entry.value;
      if (entry.key is! String ||
          rawLines is! List ||
          rawLines.any((Object? line) => line is! int || line < 1)) {
        context.unavailable(rule, 'Invalid changedLines evidence.');
        return;
      }
      changedLines[entry.key as String] = rawLines.cast<int>().toSet();
    }
  }

  for (final String path in context.targets) {
    final Map<String, List<int>>? fileBranches = branches[path];
    if (rawChangedLines is Map && !changedLines.containsKey(path)) {
      continue;
    }
    if (fileBranches == null) {
      context.unavailable(rule, 'Missing branch data for $path.');
      continue;
    }
    int total = 0;
    int covered = 0;
    int? firstUncoveredLine;
    for (final MapEntry<String, List<int>> entry in fileBranches.entries) {
      final int? line = int.tryParse(entry.key);
      if (line == null || line < 1) {
        context.unavailable(rule, 'Invalid instrumented line in $path.');
        continue;
      }
      if (rawChangedLines is Map && !changedLines[path]!.contains(line)) {
        continue;
      }
      final List<int> hits = entry.value;
      final int lineCovered = hits.where((int hit) => hit > 0).length;
      total += hits.length;
      covered += lineCovered;
      if (lineCovered < hits.length &&
          (firstUncoveredLine == null || line < firstUncoveredLine)) {
        firstUncoveredLine = line;
      }
    }
    if (total > 0 && covered / total < 0.9) {
      final List<String> sourceLines = context.sources[path]!.split('\n');
      final int line = firstUncoveredLine!;
      final int offset = sourceLines
          .take(line - 1)
          .fold<int>(
            0,
            (int sum, String sourceLine) => sum + sourceLine.length + 1,
          );
      final int percent = covered * 100 ~/ total;
      context.report(
        rule,
        path,
        offset,
        'Branch coverage $percent% is below 90%.',
      );
    }
  }
}
