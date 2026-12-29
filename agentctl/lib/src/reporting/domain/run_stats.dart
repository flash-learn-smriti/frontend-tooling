import 'package:agentctl/src/chain/domain/ledger.dart';

class RunTimes {
  const RunTimes({
    this.runs = 0,
    this.active = Duration.zero,
    this.halted = Duration.zero,
    this.slept = Duration.zero,
  });

  final int runs;

  final Duration active;

  final Duration halted;

  final Duration slept;
}

class _RunClock {
  int runs = 0;
  DateTime? open;
  DateTime? last;
  Duration spans = Duration.zero;
  Duration halted = Duration.zero;
  DateTime? lastEnd;
  int slept = 0;

  void close(DateTime end) {
    final DateTime? start = open;
    if (start == null) {
      return;
    }
    spans += end.difference(start);
    lastEnd = end;
    open = null;
  }

  void start(DateTime ts) {
    if (open != null) {
      close(last ?? ts);
    }
    final DateTime? end = lastEnd;
    if (end != null && ts.isAfter(end)) {
      halted += ts.difference(end);
    }
    open = ts;
    runs++;
  }
}

RunTimes runTimes(List<LedgerRow> records, {DateTime? now}) {
  final _RunClock clock = _RunClock();
  for (final LedgerRow r in records) {
    final DateTime? ts = r.ts;
    if (r is SleepRow) {
      clock.slept += r.seconds;
    }
    if (ts == null) {
      continue;
    }
    switch (r) {
      case RunStartRow():
        clock.start(ts);
      case RunEndRow():
        clock.close(ts);
      default:
        break;
    }
    clock.last = ts;
  }
  if (clock.open != null) {
    clock.close(now ?? clock.last ?? clock.open!);
  }
  final Duration sleeping = Duration(seconds: clock.slept);
  final Duration active = clock.spans - sleeping;
  return RunTimes(
    runs: clock.runs,
    active: active.isNegative ? Duration.zero : active,
    halted: clock.halted,
    slept: sleeping,
  );
}

class Launch {
  Launch(AgentRow r)
    : key = r.key,
      role = r.role,
      model = r.model,
      effort = r.effort,
      rung = r.rung,
      attempt = r.attempt,
      subtype = r.subtype,
      turns = r.turns,
      usage = r.usage,
      peakContext = r.peakContext,
      time = Duration(milliseconds: r.durationMs);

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

List<Launch> launchesIn(List<LedgerRow> records) => <Launch>[
  for (final AgentRow r in records.whereType<AgentRow>()) Launch(r),
];

class GateStat {
  GateStat(this.name);

  final String name;
  int runs = 0;
  int failures = 0;
  Duration total = Duration.zero;
  Duration longest = Duration.zero;

  int? packagesRun;
  int? packagesCached;
}

List<GateStat> gateStatsIn(List<LedgerRow> records) {
  final Map<String, GateStat> stats = <String, GateStat>{};
  for (final GateRow r in records.whereType<GateRow>()) {
    final String name = r.gate.split(' ').first;
    final GateStat s = stats.putIfAbsent(name, () => GateStat(name));
    final Duration took = Duration(seconds: r.seconds);
    s
      ..runs += 1
      ..failures += r.ok ? 0 : 1
      ..total += took;
    if (took > s.longest) {
      s.longest = took;
    }
    final int? run = r.packagesRun;
    final int? cached = r.packagesCached;
    if (run != null) {
      s.packagesRun = (s.packagesRun ?? 0) + run;
    }
    if (cached != null) {
      s.packagesCached = (s.packagesCached ?? 0) + cached;
    }
  }
  return stats.values.toList();
}

Duration gateTime(List<GateStat> gates) =>
    gates.fold(Duration.zero, (Duration a, GateStat g) => a + g.total);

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

typedef Ruling = ({String step, String verdict});

List<Ruling> rulingsIn(List<LedgerRow> records) => <Ruling>[
  for (final RulingRow r in records.whereType<RulingRow>())
    (step: r.step, verdict: r.verdict),
];

int maxPassedRung(List<LedgerRow> records) => records.whereType<PassRow>().fold(
  0,
  (int m, PassRow r) => r.rung > m ? r.rung : m,
);
