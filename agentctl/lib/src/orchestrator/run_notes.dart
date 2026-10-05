import 'dart:convert';

import 'ledger.dart';
import 'run_stats.dart';

/// Where a chain's gates failed and why, from its ledger: one entry per gate
/// and unit that failed at least once, then one per halt, in ledger order.
class RunFailure {
  RunFailure({
    required this.kind,
    required this.where,
    required this.gate,
    required this.cause,
  });

  /// `gate` or `halt`.
  final String kind;

  /// The step, goal or `chain`; a halt's unit of work, e.g. `05-02/check`.
  final String where;

  /// The gate and its flags, e.g. `polish --verify`; '' for a halt.
  final String gate;

  /// The first failure's summary, or the halt's reason.
  final String cause;
  String lastCause = '';
  int count = 1;
}

/// [records] of one chain's ledger as [RunFailure]s. A gate record's `key`
/// names its unit of work, e.g. `05-02/check`; an older record without one
/// is placed by its gate, `<gate> <topic> [chain] [unit] [--flags]`.
List<RunFailure> failuresIn(
  List<Map<String, Object?>> records, {
  required String topic,
  required String chain,
}) {
  final gates = <String, RunFailure>{};
  final halts = <RunFailure>[];
  for (final r in records) {
    if (r['kind'] == 'halt') {
      halts.add(
        RunFailure(
          kind: 'halt',
          where: '${r['where']}',
          gate: '',
          cause: '${r['reason']}',
        ),
      );
    }
    if (r['kind'] != 'gate' || r['ok'] == true) continue;
    final words = '${r['gate']}'.split(' ');
    final flags = [
      for (final w in words.skip(1))
        if (w.startsWith('--') && !w.contains('=')) w,
    ];
    final units = [
      for (final w in words.skip(1))
        if (w != topic && !w.startsWith('--')) w,
    ];
    if (units.length > 1 && units.first == chain) units.removeAt(0);
    final key = r['key'] as String?;
    final where = key != null
        ? _unitOf(key, words.first)
        : units.isEmpty || units.single == chain
        ? 'chain'
        : units.last;
    final gate = [words.first, ...flags].join(' ');
    final summary = '${r['summary']}';
    final seen = gates['$gate|$where'];
    if (seen == null) {
      gates['$gate|$where'] = RunFailure(
        kind: 'gate',
        where: where,
        gate: gate,
        cause: summary,
      );
    } else {
      seen
        ..count += 1
        ..lastCause = summary == seen.cause ? '' : summary;
    }
  }
  return [...gates.values, ...halts];
}

/// Folder of a topic's run notes, beside its plan.
String runsDir(String planDir) => '$planDir/runs';

/// `runs/chain-NN.md`: the chain's cost, tokens and time in the frontmatter
/// for `costs.base`; the PR's cost table, every launch and gate, the review,
/// the disputes and the failures in the body. [now] closes a run still going.
String chainRunNote({
  required String topic,
  required String chain,
  required DateTime finished,
  required Ledger ledger,
  required String costTable,
  required List<RunFailure> failures,
  Map<String, ReviewTally> review = const {},
  DateTime? now,
}) {
  final records = ledger.read();
  final launches = launchesIn(records);
  final gates = gateStatsIn(records);
  final times = runTimes(records, now: now);
  final usage = launches.fold(const Usage(), (s, l) => s + l.usage);
  double cost(bool Function(Map<String, Object?> r) where) => records
      .where((r) => r['kind'] == 'agent')
      .where(where)
      .fold(0, (s, r) => s + ((r['cost_usd'] as num?)?.toDouble() ?? 0));
  int count(String kind) => records.where((r) => r['kind'] == kind).length;
  return [
    '---',
    'tags: [chain-run]',
    'topic: $topic',
    'chain: "$chain"',
    'finished: ${_date(finished)}',
    'cost_usd: ${_money(ledger.costUsd)}',
    'tokens_m: ${(usage.total / 1e6).toStringAsFixed(2)}',
    'tokens: ${usage.total}',
    'tokens_input: ${usage.input}',
    'tokens_output: ${usage.output}',
    'tokens_cache_read: ${usage.cacheRead}',
    'tokens_cache_write: ${usage.cacheWrite}',
    'agent_runs: ${launches.length}',
    'opus_cost_usd: ${_money(cost((r) => '${r['model']}'.contains('opus')))}',
    'review_cost_usd: '
        '${_money(cost((r) => '${r['key']}'.startsWith('review/')))}',
    'gate_failures: '
        '${failures.where((f) => f.kind == 'gate').fold(0, (s, f) => s + f.count)}',
    'halts: ${failures.where((f) => f.kind == 'halt').length}',
    'max_rung: ${maxPassedRung(records)}',
    'runs: ${times.runs}',
    'active_minutes: ${_minutes(times.active)}',
    'halted_minutes: ${_minutes(times.halted)}',
    'slept_minutes: ${_minutes(times.slept)}',
    'gate_minutes: ${_minutes(gateTime(gates))}',
    'deferred_findings: ${count('deferred')}',
    'overrides: ${count('override')}',
    '---',
    '# Chain $chain run',
    '',
    'Written by the chain wrap-up from the ledger. Across features: '
        '[[costs.base]] and [[failures.base]].',
    '',
    '## Cost',
    '',
    costTable,
    '',
    '## Launches',
    '',
    launchesTable(launches),
    '',
    '## Gates',
    '',
    gatesTable(gates),
    '',
    '## Review',
    '',
    reviewTable(review),
    '',
    '## Disputes',
    '',
    disputesTable(rulingsIn(records)),
    '',
    '## Failures',
    '',
    if (failures.isEmpty) '_No gate failed and nothing halted._',
    if (failures.isNotEmpty) ...[
      '| Kind | Where | Gate | Times | Cause | Last cause |',
      '| --- | --- | --- | ---: | --- | --- |',
      for (final f in failures)
        '| ${f.kind} | ${f.where} | ${f.gate} | ${f.count} | '
            '${_cell(f.cause)} | ${_cell(f.lastCause)} |',
    ],
    '',
  ].join('\n');
}

/// One row per agent launch: two sessions on one rung are two rows.
String launchesTable(List<Launch> launches) => launches.isEmpty
    ? '_No agent has run._'
    : [
        '| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | '
            'Peak context | Minutes |',
        '| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |',
        for (final l in launches)
          '| ${l.key} | ${l.role} | ${l.model} ${l.effort} | ${l.rung} | '
              '${l.attempt} | ${l.subtype} | ${l.turns} | ${l.usage.total} | '
              '${_k(l.peakContext)} | ${_minutes(l.time)} |',
      ].join('\n');

/// One row per gate: how often it ran and failed, and what it cost in time.
String gatesTable(List<GateStat> gates) => gates.isEmpty
    ? '_No gate has run._'
    : [
        '| Gate | Runs | Failures | Minutes | Longest | Packages run | '
            'Packages cached |',
        '| --- | ---: | ---: | ---: | ---: | ---: | ---: |',
        for (final g in gates)
          '| ${g.name} | ${g.runs} | ${g.failures} | ${_minutes(g.total)} | '
              '${_minutes(g.longest)} | ${g.packagesRun ?? ''} | '
              '${g.packagesCached ?? ''} |',
      ].join('\n');

String reviewTable(Map<String, ReviewTally> review) => review.isEmpty
    ? '_Not reviewed._'
    : [
        '| Stage | Raised | Refuted | Fixed | Deferred |',
        '| --- | ---: | ---: | ---: | ---: |',
        for (final e in review.entries)
          '| ${e.key} | ${e.value.raised} | ${e.value.refuted} | '
              '${e.value.fixed} | ${e.value.deferred} |',
      ].join('\n');

String disputesTable(List<Ruling> rulings) => rulings.isEmpty
    ? '_No test was disputed._'
    : [
        '| Step | Ruling |',
        '| --- | --- |',
        for (final r in rulings) '| ${r.step} | ${r.verdict} |',
      ].join('\n');

/// The launches and gates of an unfinished chain, collapsed for its halt
/// comment: the wrap-up that would commit them has not run.
String haltTelemetry(List<Map<String, Object?>> records) => [
  '<details>',
  '<summary>Launches and gates so far</summary>',
  '',
  '### Launches',
  '',
  launchesTable(launchesIn(records)),
  '',
  '### Gates',
  '',
  gatesTable(gateStatsIn(records)),
  '',
  '</details>',
].join('\n');

/// `runs/chain-NN/<name>.md` for each failure, keyed by file name, for
/// `failures.base`.
Map<String, String> failureNotes({
  required String topic,
  required String chain,
  required DateTime finished,
  required List<RunFailure> failures,
}) {
  final out = <String, String>{};
  for (final (i, f) in failures.indexed) {
    final parts = [
      _slug(f.where),
      if (f.gate.isNotEmpty) _slug(f.gate),
    ].where((part) => part.isNotEmpty);
    final kind = f.kind == 'halt' ? 'halt' : 'failure';
    final first = parts.isEmpty
        ? '$kind-${i + 1}'
        : [if (f.kind == 'halt') 'halt', ...parts].join('-');
    var name = first;
    for (var n = 2; out.containsKey('$name.md'); n++) {
      name = '$first-$n';
    }
    out['$name.md'] = [
      '---',
      'tags: [run-failure]',
      'topic: $topic',
      'chain: "$chain"',
      'finished: ${_date(finished)}',
      'kind: ${f.kind}',
      'where: ${jsonEncode(f.where)}',
      if (f.gate.isNotEmpty) 'gate: ${jsonEncode(f.gate)}',
      'failures: ${f.count}',
      'cause: ${jsonEncode(f.cause)}',
      if (f.lastCause.isNotEmpty) 'last_cause: ${jsonEncode(f.lastCause)}',
      '---',
      f.kind == 'halt'
          ? '# Chain $chain halted at ${f.where}'
          : '# ${f.gate} failed at ${f.where} in chain $chain',
      '',
      '[[specs/$topic/runs/chain-$chain|Chain $chain run]]',
      '',
    ].join('\n');
  }
  return out;
}

/// [key] without its trailing [gate] phase: `05-02/check` is `05-02`,
/// `review/spec/S1-pin` is `review/spec/S1`, `chain-gate` is `chain`.
String _unitOf(String key, String gate) {
  if (key == gate) return 'chain';
  for (final sep in ['/', '-']) {
    if (key.endsWith('$sep$gate')) {
      return key.substring(0, key.length - gate.length - 1);
    }
  }
  return key;
}

String _date(DateTime d) => d.toUtc().toIso8601String().substring(0, 10);

String _money(double d) => d.toStringAsFixed(2);

String _minutes(Duration d) => (d.inSeconds / 60).toStringAsFixed(1);

String _k(int n) => n == 0 ? '—' : '${(n / 1000).toStringAsFixed(1)}k';

String _slug(String s) =>
    s.replaceAll(RegExp('[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

String _cell(String s) => s.replaceAll('|', r'\|').replaceAll('\n', ' ');
