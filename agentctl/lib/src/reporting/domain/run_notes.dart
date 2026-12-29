import 'dart:convert';

import 'package:agentctl/src/agents/domain/rule_ids.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';

part 'run_notes_findings.dart';

class RunFailure {
  RunFailure({
    required this.kind,
    required this.where,
    required this.gate,
    required this.cause,
  });

  final String kind;

  final String where;

  final String gate;

  final String cause;
  String lastCause = '';
  int count = 1;
}

List<RunFailure> failuresIn(
  List<LedgerRow> records, {
  required String topic,
  required String chain,
}) {
  final Map<String, RunFailure> gates = <String, RunFailure>{};
  final List<RunFailure> halts = <RunFailure>[];
  for (final LedgerRow r in records) {
    if (r is HaltRow) {
      halts.add(
        RunFailure(kind: 'halt', where: r.where, gate: '', cause: r.reason),
      );
    }
    if (r is GateRow && !r.ok) {
      _addGateFailure(gates, r, topic: topic, chain: chain);
    }
  }
  return <RunFailure>[...gates.values, ...halts];
}

void _addGateFailure(
  Map<String, RunFailure> gates,
  GateRow r, {
  required String topic,
  required String chain,
}) {
  final List<String> words = r.gate.split(' ');
  final List<String> flags = _gateFlags(words);
  final List<String> units = _gateUnits(words, topic: topic, chain: chain);
  final String where = _failureWhere(r.key, words.first, units, chain);
  final String gate = <String>[words.first, ...flags].join(' ');
  final String summary = r.summary;
  final RunFailure? seen = gates['$gate|$where'];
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

List<String> _gateFlags(List<String> words) => <String>[
  for (final String w in words.skip(1))
    if (w.startsWith('--') && !w.contains('=')) w,
];

List<String> _gateUnits(
  List<String> words, {
  required String topic,
  required String chain,
}) {
  final List<String> units = <String>[
    for (final String w in words.skip(1))
      if (w != topic && !w.startsWith('--')) w,
  ];
  if (units.length > 1 && units.first == chain) {
    units.removeAt(0);
  }
  return units;
}

String _failureWhere(
  String key,
  String gate,
  List<String> units,
  String chain,
) {
  if (key.isNotEmpty) {
    return _unitOf(key, gate);
  }
  return units.isEmpty || units.single == chain ? 'chain' : units.last;
}

String runsDir(String planDir) => '$planDir/runs';

const String gateFailuresFile = 'gate-failures.md';

String gateFailuresPath(String planDir) =>
    '${runsDir(planDir)}/$gateFailuresFile';

String chainRunNote({
  required String topic,
  required String chain,
  required DateTime finished,
  required Ledger ledger,
  required String costTable,
  required List<RunFailure> failures,
  Map<String, ReviewTally> review = const <String, ReviewTally>{},
  DateTime? now,
  String? gateFailuresPath,
}) {
  final List<LedgerRow> rows = ledger.rows();
  final List<VerdictRow> confirmed = confirmedFindingsIn(rows);
  final List<Launch> launches = launchesIn(rows);
  final List<GateStat> gates = gateStatsIn(rows);
  final RunTimes times = runTimes(rows, now: now);
  final Usage usage = launches.fold(
    const Usage(),
    (Usage s, Launch l) => s + l.usage,
  );
  double cost(bool Function(AgentRow r) where) => rows
      .whereType<AgentRow>()
      .where(where)
      .fold(0, (double s, AgentRow r) => s + r.costUsd);
  return <String>[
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
    'opus_cost_usd: ${_money(cost((AgentRow r) => r.model.contains('opus')))}',
    'review_cost_usd: ${_money(cost((AgentRow r) => r.key.startsWith('review/')))}',
    'gate_failures: ${failures.where((RunFailure f) => f.kind == 'gate').fold(0, (int s, RunFailure f) => s + f.count)}',
    'halts: ${failures.where((RunFailure f) => f.kind == 'halt').length}',
    'max_rung: ${maxPassedRung(rows)}',
    'runs: ${times.runs}',
    'active_minutes: ${_minutes(times.active)}',
    'halted_minutes: ${_minutes(times.halted)}',
    'slept_minutes: ${_minutes(times.slept)}',
    'gate_minutes: ${_minutes(gateTime(gates))}',
    'deferred_findings: ${rows.whereType<DeferredRow>().length}',
    'findings_confirmed: ${confirmed.length}',
    'findings_judgment: ${confirmed.where((VerdictRow r) => r.rule == 'judgment').length}',
    'findings_rule_tagged: ${confirmed.where((VerdictRow r) => isRuleTag(r.rule)).length}',
    'findings_rule_bugs: ${confirmed.where((VerdictRow r) => isShippedRule(r.rule)).length}',
    'amendments: ${rows.whereType<AmendmentRow>().length}',
    'overrides: ${rows.whereType<OverrideRow>().length}',
    'mutation_survivors: ${rows.whereType<MutationRow>().fold(0, (int s, MutationRow r) => s + r.survivors)}',
    '---',
    '# Chain $chain run',
    '',
    'Written by the chain wrap-up from the ledger. Across features: [[costs.base]], [[failures.base]] and [[findings.base]].',
    if (gateFailuresPath != null) ...<String>[
      '',
      'Rule ids and files behind each failed gate, written when the feature finishes: `$gateFailuresPath`.',
    ],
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
    '## Findings by rule',
    '',
    findingsByRuleTable(confirmed),
    '',
    '## Rule bugs',
    '',
    ruleBugsTable(confirmed),
    '',
    '## Disputes',
    '',
    disputesTable(rulingsIn(rows)),
    '',
    '## Survivors',
    '',
    survivorsTable(rows.whereType<MutationRow>().toList()),
    '',
    '## Amendments',
    '',
    amendmentsTable(rows.whereType<AmendmentRow>().toList()),
    '',
    '## Warnings',
    '',
    warningsList(rows.whereType<WarningRow>().toList()),
    '',
    '## Failures',
    '',
    if (failures.isEmpty) '_No gate failed and nothing halted._',
    if (failures.isNotEmpty) ...<String>[
      '| Kind | Where | Gate | Times | Cause | Last cause |',
      '| --- | --- | --- | ---: | --- | --- |',
      for (final RunFailure f in failures)
        '| ${f.kind} | ${f.where} | ${f.gate} | ${f.count} | ${_cell(f.cause)} | ${_cell(f.lastCause)} |',
    ],
    '',
  ].join('\n');
}

String launchesTable(List<Launch> launches) => launches.isEmpty
    ? '_No agent has run._'
    : <String>[
        '| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |',
        '| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |',
        for (final Launch l in launches)
          '| ${l.key} | ${l.role} | ${l.model} ${l.effort} | ${l.rung} | ${l.attempt} | ${l.subtype} | ${l.turns} | ${l.usage.total} | ${_k(l.peakContext)} | ${_minutes(l.time)} |',
      ].join('\n');

String gatesTable(List<GateStat> gates) => gates.isEmpty
    ? '_No gate has run._'
    : <String>[
        '| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |',
        '| --- | ---: | ---: | ---: | ---: | ---: | ---: |',
        for (final GateStat g in gates)
          '| ${g.name} | ${g.runs} | ${g.failures} | ${_minutes(g.total)} | ${_minutes(g.longest)} | ${g.packagesRun ?? ''} | ${g.packagesCached ?? ''} |',
      ].join('\n');

String reviewTable(Map<String, ReviewTally> review) => review.isEmpty
    ? '_Not reviewed._'
    : <String>[
        '| Stage | Raised | Refuted | Fixed | Deferred |',
        '| --- | ---: | ---: | ---: | ---: |',
        for (final MapEntry<String, ReviewTally> e in review.entries)
          '| ${e.key} | ${e.value.raised} | ${e.value.refuted} | ${e.value.fixed} | ${e.value.deferred} |',
      ].join('\n');

String disputesTable(List<Ruling> rulings) => rulings.isEmpty
    ? '_No test was disputed._'
    : <String>[
        '| Step | Ruling |',
        '| --- | --- |',
        for (final Ruling r in rulings) '| ${r.step} | ${r.verdict} |',
      ].join('\n');

String warningsList(List<WarningRow> rows) => rows.isEmpty
    ? '_No warnings._'
    : <String>[
        for (final WarningRow r in rows) '- `${r.where}`: ${_cell(r.message)}',
      ].join('\n');

String amendmentsTable(List<AmendmentRow> rows) => rows.isEmpty
    ? '_No spec was amended._'
    : <String>[
        '| Step | Commit | Summary |',
        '| --- | --- | --- |',
        for (final AmendmentRow r in rows)
          '| ${r.step} | ${r.sha.length > 8 ? r.sha.substring(0, 8) : r.sha} | ${_cell(r.summary)} |',
      ].join('\n');

String survivorsTable(List<MutationRow> rows) => rows.isEmpty
    ? '_No hunk was mutated._'
    : <String>[
        '| Step | Hunks tried | Survivors | Skipped | Minutes |',
        '| --- | ---: | ---: | ---: | ---: |',
        for (final MutationRow r in rows)
          '| ${r.key} | ${r.hunksTried} | ${r.survivors} | ${r.skipped} | ${(r.seconds / 60).toStringAsFixed(1)} |',
      ].join('\n');

String haltTelemetry(List<LedgerRow> rows) {
  return <String>[
    '<details>',
    '<summary>Launches and gates so far</summary>',
    '',
    '### Launches',
    '',
    launchesTable(launchesIn(rows)),
    '',
    '### Gates',
    '',
    gatesTable(gateStatsIn(rows)),
    '',
    '</details>',
  ].join('\n');
}

Map<String, String> failureNotes({
  required String topic,
  required String chain,
  required DateTime finished,
  required List<RunFailure> failures,
}) {
  final Map<String, String> out = <String, String>{};
  for (final (int i, RunFailure f) in failures.indexed) {
    final String name = _uniqueNoteName(_baseNoteName(i, f), out);
    out['$name.md'] = _failureNote(
      f,
      topic: topic,
      chain: chain,
      finished: finished,
    );
  }
  return out;
}

String _baseNoteName(int i, RunFailure f) {
  final Iterable<String> parts = <String>[
    _slug(f.where),
    if (f.gate.isNotEmpty) _slug(f.gate),
  ].where((String part) => part.isNotEmpty);
  if (parts.isEmpty) {
    final String kind = f.kind == 'halt' ? 'halt' : 'failure';
    return '$kind-${i + 1}';
  }
  return <String>[if (f.kind == 'halt') 'halt', ...parts].join('-');
}

String _uniqueNoteName(String first, Map<String, String> taken) {
  String name = first;
  for (int n = 2; taken.containsKey('$name.md'); n++) {
    name = '$first-$n';
  }
  return name;
}

String _failureNote(
  RunFailure f, {
  required String topic,
  required String chain,
  required DateTime finished,
}) => <String>[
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
  if (f.kind == 'halt')
    '# Chain $chain halted at ${f.where}'
  else
    '# ${f.gate} failed at ${f.where} in chain $chain',
  '',
  '[[specs/$topic/runs/chain-$chain|Chain $chain run]]',
  '',
].join('\n');

String _unitOf(String key, String gate) {
  if (key == gate) {
    return 'chain';
  }
  for (final String sep in <String>['/', '-']) {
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
