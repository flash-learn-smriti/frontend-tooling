/// A feature's measured pace and how it compares with the plan and the
/// milestone estimate; the rules are in the spec note `estimates`.
library;

import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

import 'core/failure_bridge.dart';
import 'orchestrator/repo.dart';
import 'orchestrator/trailers.dart';
import 'result.dart';
import 'spec.dart' show specsRoot;
import 'workspace.dart';

class Actuals {
  const Actuals({required this.days, required this.stepsPerDay});

  /// Rounded to 0.1.
  final double days;

  /// Rounded to 0.1.
  final double stepsPerDay;
}

double _tenth(double x) => (x * 10).round() / 10;

String _n(num x) =>
    x == x.roundToDouble() ? '${x.round()}' : x.toStringAsFixed(1);

Actuals actualsFor({
  required DateTime start,
  required DateTime end,
  required int plannedSteps,
}) {
  final days = _tenth(end.difference(start).inMinutes / 60 / 24);
  return Actuals(
    days: days,
    stepsPerDay: _tenth(plannedSteps / (days == 0 ? 0.1 : days)),
  );
}

/// A number from requirements.md's leading frontmatter; null when absent.
double? frontmatterNumber(String doc, String key) {
  final front = RegExp(r'^---\r?\n.*?\r?\n---', dotAll: true).firstMatch(doc);
  if (front == null) return null;
  final m = RegExp(
    '^${RegExp.escape(key)}:[ \\t]*([0-9.]+)[ \\t]*\$',
    multiLine: true,
  ).firstMatch(front[0]!);
  return m == null ? null : double.tryParse(m[1]!);
}

String driftReport({
  int? estimateSteps,
  int? estimateDays,
  required int plannedSteps,
  required int plannedDays,
  required Actuals actual,
}) {
  final estimated = estimateSteps != null || estimateDays != null;
  final ahead = _tenth(plannedDays - actual.days);
  final scope = estimateSteps == null ? null : plannedSteps - estimateSteps;
  return [
    '| | Steps | Days |',
    '| --- | --- | --- |',
    if (estimated)
      '| Estimate (milestone) | ${estimateSteps ?? '—'} | ${estimateDays ?? '—'} |',
    '| Plan | $plannedSteps | $plannedDays |',
    '| Actual | $plannedSteps | ${_n(actual.days)} |',
    '',
    'Speed: ${ahead == 0
        ? 'on plan'
        : ahead > 0
        ? '${_n(ahead)} days ahead of plan'
        : '${_n(-ahead)} days behind plan'}',
    if (scope != null)
      'Scope: ${scope >= 0 ? '+' : '-'}${scope.abs()} steps vs. the milestone estimate',
  ].join('\n');
}

Future<DateTime?> featureStartedAt(Repo repo, String topic) async {
  final log = await repo.gitRepository.out([
    'log',
    '--all',
    '--format=%cI%x1f%B%x1e',
  ]).orThrow();
  DateTime? earliest;
  for (final record in log.split('\x1e')) {
    final parts = record.trim().split('\x1f');
    if (parts.length < 2) continue;
    final t = parseTrailers(parts[1]);
    if (t['Topic'] != topic || t['Phase'] != 'start') continue;
    final at = DateTime.parse(parts[0]).toUtc();
    if (earliest == null || at.isBefore(earliest)) earliest = at;
  }
  return earliest;
}

/// The median `steps_per_day_actual` over the finished features' specs; from
/// three on it is what to plan with, before that [configured] stands.
GateResult estimates(Workspace ws, {required int configured}) {
  final found = <double>[];
  if (ws.exists(specsRoot)) {
    final dirs = ws.files
        .list(ws.abs(specsRoot))
        .orThrow()
        .where((e) => e.type == EntryType.directory);
    for (final dir in dirs) {
      final rel = '$specsRoot/${p.basename(dir.path)}/requirements.md';
      if (!ws.exists(rel)) continue;
      final v = frontmatterNumber(ws.read(rel), 'steps_per_day_actual');
      if (v != null) found.add(v);
    }
  }
  found.sort();
  final n = found.length;
  final median = n == 0
      ? null
      : _tenth(
          n.isOdd ? found[n ~/ 2] : (found[n ~/ 2 - 1] + found[n ~/ 2]) / 2,
        );
  final recommend = median != null && n >= 3;
  final noun = n == 1 ? 'feature' : 'features';
  return GateResult(
    'estimates',
    ok: true,
    summary: median == null
        ? 'no finished features yet — keep $configured'
        : '$n finished $noun, median ${_n(median)} steps/day — '
              '${recommend ? 'recommended ${median.toStringAsFixed(1)} (configured $configured)' : 'keep $configured until 3 are finished'}',
    data: {
      'median': median,
      'finished': n,
      'recommended': recommend ? median : configured,
    },
  );
}
