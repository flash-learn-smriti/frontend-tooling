import 'ledger.dart';

/// Where a chain's time went: the spans of its runs and the gaps between
/// them, from `run_start` and `run_end` records.
class RunTimes {
  const RunTimes({
    this.runs = 0,
    this.active = Duration.zero,
    this.halted = Duration.zero,
    this.slept = Duration.zero,
  });

  /// Runs of the chain: `run_start` records.
  final int runs;

  /// Time inside runs, usage-limit sleeps not counted.
  final Duration active;

  /// Time between one run's end and the next one's start.
  final Duration halted;

  /// Time spent waiting out usage limits.
  final Duration slept;
}

DateTime? _stamp(Map<String, Object?> r) => DateTime.tryParse('${r['ts']}');

/// [records] of one chain's ledger as [RunTimes]. A run that died has no
/// `run_end`: it ends at the last record before the next run starts. The last
/// run, still going, ends at [now] when given, else at the last record.
RunTimes runTimes(List<Map<String, Object?>> records, {DateTime? now}) {
  var runs = 0;
  DateTime? open;
  DateTime? last;
  var spans = Duration.zero;
  var halted = Duration.zero;
  DateTime? lastEnd;
  var slept = 0;

  void close(DateTime end) {
    final start = open;
    if (start == null) return;
    spans += end.difference(start);
    lastEnd = end;
    open = null;
  }

  for (final r in records) {
    final ts = _stamp(r);
    if (r['kind'] == 'sleep') slept += (r['seconds'] as num?)?.toInt() ?? 0;
    if (ts == null) continue;
    switch (r['kind']) {
      case 'run_start':
        if (open != null) close(last ?? ts);
        final end = lastEnd;
        if (end != null && ts.isAfter(end)) halted += ts.difference(end);
        open = ts;
        runs++;
      case 'run_end':
        close(ts);
    }
    last = ts;
  }
  if (open != null) close(now ?? last ?? open!);
  final sleeping = Duration(seconds: slept);
  final active = spans - sleeping;
  return RunTimes(
    runs: runs,
    active: active.isNegative ? Duration.zero : active,
    halted: halted,
    slept: sleeping,
  );
}

/// One agent launch, from an `agent` record.
class Launch {
  Launch(Map<String, Object?> r)
    : key = '${r['key']}',
      role = '${r['role']}',
      model = '${r['model'] ?? ''}',
      effort = '${r['effort'] ?? ''}',
      rung = (r['rung'] as num?)?.toInt() ?? 0,
      attempt = (r['attempt'] as num?)?.toInt() ?? 0,
      subtype = '${r['subtype'] ?? ''}',
      turns = (r['turns'] as num?)?.toInt() ?? 0,
      usage = r['usage'] is Map<String, Object?>
          ? Usage.fromJson(r['usage']! as Map<String, Object?>)
          : const Usage(),
      peakContext = ((r['context'] as Map?)?['peak'] as num?)?.toInt() ?? 0,
      time = Duration(milliseconds: (r['duration_ms'] as num?)?.toInt() ?? 0);

  final String key;
  final String role;
  final String model;
  final String effort;
  final int rung;
  final int attempt;
  final String subtype;
  final int turns;
  final Usage usage;
  final int peakContext;
  final Duration time;
}

List<Launch> launchesIn(List<Map<String, Object?>> records) => [
  for (final r in records)
    if (r['kind'] == 'agent') Launch(r),
];

/// What one gate cost across a chain.
class GateStat {
  GateStat(this.name);

  /// The gate's own name, without its arguments: `red`, `chain-gate`.
  final String name;
  int runs = 0;
  int failures = 0;
  Duration total = Duration.zero;
  Duration longest = Duration.zero;

  /// Packages tested and packages skipped on the cache, when the gate says.
  int? packagesRun;
  int? packagesCached;
}

/// Every `gate` record of [records], passes included, per gate in order of
/// first appearance.
List<GateStat> gateStatsIn(List<Map<String, Object?>> records) {
  final stats = <String, GateStat>{};
  for (final r in records) {
    if (r['kind'] != 'gate') continue;
    final name = '${r['gate']}'.split(' ').first;
    final s = stats.putIfAbsent(name, () => GateStat(name));
    final took = Duration(seconds: (r['seconds'] as num?)?.toInt() ?? 0);
    s
      ..runs += 1
      ..failures += r['ok'] == true ? 0 : 1
      ..total += took;
    if (took > s.longest) s.longest = took;
    final run = (r['packages_run'] as num?)?.toInt();
    final cached = (r['packages_cached'] as num?)?.toInt();
    if (run != null) s.packagesRun = (s.packagesRun ?? 0) + run;
    if (cached != null) s.packagesCached = (s.packagesCached ?? 0) + cached;
  }
  return stats.values.toList();
}

Duration gateTime(List<GateStat> gates) =>
    gates.fold(Duration.zero, (a, g) => a + g.total);

/// What a review stage raised and what became of it.
class ReviewTally {
  const ReviewTally({
    required this.raised,
    required this.refuted,
    required this.fixed,
    required this.deferred,
  });

  final int raised;
  final int refuted;
  final int fixed;
  final int deferred;
}

/// An arbiter's ruling on a step's test dispute.
typedef Ruling = ({String step, String verdict});

List<Ruling> rulingsIn(List<Map<String, Object?>> records) => [
  for (final r in records)
    if (r['kind'] == 'ruling')
      (step: '${r['step']}', verdict: '${r['verdict']}'),
];

/// The highest rung a unit of work passed at (0: none needed an agent).
int maxPassedRung(List<Map<String, Object?>> records) =>
    records.where((r) => r['kind'] == 'pass').fold(0, (m, r) {
      final rung = (r['rung'] as num?)?.toInt() ?? 0;
      return rung > m ? rung : m;
    });
