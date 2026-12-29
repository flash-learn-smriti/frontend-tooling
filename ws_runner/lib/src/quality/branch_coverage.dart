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

  final Map<String, Map<String, List<int>>>? branches = _parseBranches(
    context,
    rule,
    rawBranches,
  );
  if (branches == null) {
    return;
  }
  final Map<String, Set<int>>? changedLines = _parseChangedLines(
    context,
    rule,
    rawChangedLines,
  );
  if (changedLines == null) {
    return;
  }
  _checkTargets(
    context,
    rule,
    branches,
    rawChangedLines is Map ? changedLines : null,
  );
}

Map<String, Map<String, List<int>>>? _parseBranches(
  QualityContext context,
  String rule,
  Map<dynamic, dynamic> rawBranches,
) {
  final Map<String, Map<String, List<int>>> branches =
      <String, Map<String, List<int>>>{};
  for (final MapEntry<dynamic, dynamic> entry in rawBranches.entries) {
    if (entry.key is! String || entry.value is! Map) {
      context.unavailable(rule, 'Invalid branches evidence.');
      return null;
    }
    final Map<String, List<int>>? fileBranches = _parseFileBranches(
      context,
      rule,
      entry.value as Map<Object?, Object?>,
    );
    if (fileBranches == null) {
      return null;
    }
    branches[entry.key as String] = fileBranches;
  }
  return branches;
}

Map<String, List<int>>? _parseFileBranches(
  QualityContext context,
  String rule,
  Map<Object?, Object?> rawFile,
) {
  final Map<String, List<int>> fileBranches = <String, List<int>>{};
  for (final MapEntry<Object?, Object?> lineEntry in rawFile.entries) {
    final Object? rawHits = lineEntry.value;
    if (lineEntry.key is! String ||
        rawHits is! List ||
        rawHits.isEmpty ||
        rawHits.any((Object? hit) => hit is! int || hit < 0)) {
      context.unavailable(rule, 'Invalid branch hit counts.');
      return null;
    }
    fileBranches[lineEntry.key.toString()] = rawHits.cast<int>();
  }
  return fileBranches;
}

Map<String, Set<int>>? _parseChangedLines(
  QualityContext context,
  String rule,
  Object? rawChangedLines,
) {
  final Map<String, Set<int>> changedLines = <String, Set<int>>{};
  if (rawChangedLines is! Map) {
    return changedLines;
  }
  for (final MapEntry<dynamic, dynamic> entry in rawChangedLines.entries) {
    final Object? rawLines = entry.value;
    if (entry.key is! String ||
        rawLines is! List ||
        rawLines.any((Object? line) => line is! int || line < 1)) {
      context.unavailable(rule, 'Invalid changedLines evidence.');
      return null;
    }
    changedLines[entry.key as String] = rawLines.cast<int>().toSet();
  }
  return changedLines;
}

void _checkTargets(
  QualityContext context,
  String rule,
  Map<String, Map<String, List<int>>> branches,
  Map<String, Set<int>>? changedLines,
) {
  for (final String path in context.targets) {
    if (changedLines != null && !changedLines.containsKey(path)) {
      continue;
    }
    final Map<String, List<int>>? fileBranches = branches[path];
    if (fileBranches == null) {
      context.unavailable(rule, 'Missing branch data for $path.');
      continue;
    }
    final _BranchTally tally = _tally(
      context,
      rule,
      path,
      fileBranches,
      changedLines?[path],
    );
    if (tally.total > 0 && tally.covered / tally.total < 0.9) {
      _reportLowCoverage(context, rule, path, tally);
    }
  }
}

_BranchTally _tally(
  QualityContext context,
  String rule,
  String path,
  Map<String, List<int>> fileBranches,
  Set<int>? changed,
) {
  final _BranchTally tally = _BranchTally();
  for (final MapEntry<String, List<int>> entry in fileBranches.entries) {
    final int? line = int.tryParse(entry.key);
    if (line == null || line < 1) {
      context.unavailable(rule, 'Invalid instrumented line in $path.');
      continue;
    }
    if (changed != null && !changed.contains(line)) {
      continue;
    }
    final List<int> hits = entry.value;
    final int lineCovered = hits.where((int hit) => hit > 0).length;
    tally
      ..total += hits.length
      ..covered += lineCovered;
    if (lineCovered < hits.length &&
        (tally.firstUncoveredLine == null ||
            line < tally.firstUncoveredLine!)) {
      tally.firstUncoveredLine = line;
    }
  }
  return tally;
}

void _reportLowCoverage(
  QualityContext context,
  String rule,
  String path,
  _BranchTally tally,
) {
  final List<String> sourceLines = context.sources[path]!.split('\n');
  final int line = tally.firstUncoveredLine!;
  final int offset = sourceLines
      .take(line - 1)
      .fold<int>(
        0,
        (int sum, String sourceLine) => sum + sourceLine.length + 1,
      );
  final int percent = tally.covered * 100 ~/ tally.total;
  context.report(rule, path, offset, 'Branch coverage $percent% is below 90%.');
}

class _BranchTally {
  int total = 0;
  int covered = 0;
  int? firstUncoveredLine;
}
