library;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec.dart'
    show frontmatterNumber, specsRoot;
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

class Actuals {
  const Actuals({required this.days, required this.stepsPerDay});

  final double days;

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
  final double days = _tenth(end.difference(start).inMinutes / 60 / 24);
  return Actuals(
    days: days,
    stepsPerDay: _tenth(plannedSteps / (days == 0 ? 0.1 : days)),
  );
}

String driftReport({
  required int plannedSteps,
  required int plannedDays,
  required Actuals actual,
  int? estimateSteps,
  int? estimateDays,
}) {
  final bool estimated = estimateSteps != null || estimateDays != null;
  final double ahead = _tenth(plannedDays - actual.days);
  final int? scope = estimateSteps == null
      ? null
      : plannedSteps - estimateSteps;
  return <String>[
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
  final String log = await repo.gitRepository.out(<String>[
    'log',
    '--all',
    '--format=%cI%x1f%B%x1e',
  ]).orThrow();
  DateTime? earliest;
  for (final String record in log.split('\x1e')) {
    final List<String> parts = record.trim().split('\x1f');
    if (parts.length < 2) {
      continue;
    }
    final Map<String, String> t = parseTrailers(parts[1]);
    if (t['Topic'] != topic || t['Phase'] != 'start') {
      continue;
    }
    final DateTime at = DateTime.parse(parts[0]).toUtc();
    if (earliest == null || at.isBefore(earliest)) {
      earliest = at;
    }
  }
  return earliest;
}

GateResult estimates(Workspace ws, {required int configured}) {
  final List<double> found = <double>[];
  if (ws.exists(specsRoot)) {
    final Iterable<FileEntry> dirs = ws.files
        .list(ws.abs(specsRoot))
        .orThrow()
        .where((FileEntry e) => e.type == EntryType.directory);
    for (final FileEntry dir in dirs) {
      final String rel = '$specsRoot/${p.basename(dir.path)}/requirements.md';
      if (!ws.exists(rel)) {
        continue;
      }
      final double? v = frontmatterNumber(ws.read(rel), 'steps_per_day_actual');
      if (v != null) {
        found.add(v);
      }
    }
  }
  found.sort();
  final int n = found.length;
  final double? median = n == 0
      ? null
      : _tenth(
          n.isOdd ? found[n ~/ 2] : (found[n ~/ 2 - 1] + found[n ~/ 2]) / 2,
        );
  final bool recommend = median != null && n >= 3;
  final String noun = n == 1 ? 'feature' : 'features';
  return GateResult(
    'estimates',
    ok: true,
    summary: median == null
        ? 'no finished features yet — keep $configured'
        : '$n finished $noun, median ${_n(median)} steps/day — '
              '${recommend ? 'recommended ${median.toStringAsFixed(1)} (configured $configured)' : 'keep $configured until 3 are finished'}',
    data: <String, Object?>{
      'median': median,
      'finished': n,
      'recommended': recommend ? median : configured,
    },
  );
}
