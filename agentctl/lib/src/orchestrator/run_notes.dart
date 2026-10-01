import 'dart:convert';

import 'ledger.dart';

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

/// `runs/chain-NN.md`: the chain's cost in the frontmatter for
/// `costs.base`, the PR's cost table and the failures in the body.
String chainRunNote({
  required String topic,
  required String chain,
  required DateTime finished,
  required Ledger ledger,
  required String costTable,
  required List<RunFailure> failures,
}) {
  final runs = ledger.agentRuns.toList();
  double cost(bool Function(Map<String, Object?> r) where) => runs
      .where(where)
      .fold(0, (s, r) => s + ((r['cost_usd'] as num?)?.toDouble() ?? 0));
  final rungs = [
    for (final r in ledger.read())
      if (r['kind'] == 'pass') (r['rung'] as num?)?.toInt() ?? 0,
  ];
  return [
    '---',
    'tags: [chain-run]',
    'topic: $topic',
    'chain: "$chain"',
    'finished: ${_date(finished)}',
    'cost_usd: ${_money(ledger.costUsd)}',
    'tokens_m: ${(ledger.usage.total / 1e6).toStringAsFixed(2)}',
    'agent_runs: ${runs.length}',
    'opus_cost_usd: ${_money(cost((r) => '${r['model']}'.contains('opus')))}',
    'review_cost_usd: '
        '${_money(cost((r) => '${r['key']}'.startsWith('review/')))}',
    'gate_failures: '
        '${failures.where((f) => f.kind == 'gate').fold(0, (s, f) => s + f.count)}',
    'halts: ${failures.where((f) => f.kind == 'halt').length}',
    'max_rung: ${rungs.fold(0, (a, b) => a > b ? a : b)}',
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

/// `runs/chain-NN/<name>.md` for each failure, keyed by file name, for
/// `failures.base`.
Map<String, String> failureNotes({
  required String topic,
  required String chain,
  required DateTime finished,
  required List<RunFailure> failures,
}) {
  final out = <String, String>{};
  for (final f in failures) {
    final base = [
      if (f.kind == 'halt') 'halt',
      _slug(f.where),
      if (f.gate.isNotEmpty) _slug(f.gate),
    ].join('-');
    var name = base;
    for (var n = 2; out.containsKey('$name.md'); n++) {
      name = '$base-$n';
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

String _slug(String s) =>
    s.replaceAll(RegExp('[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

String _cell(String s) => s.replaceAll('|', r'\|').replaceAll('\n', ' ');
