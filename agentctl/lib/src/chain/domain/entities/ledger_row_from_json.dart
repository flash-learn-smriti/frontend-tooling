part of 'ledger_row.dart';

String _s(Map<String, Object?> j, String k) =>
    j.containsKey(k) ? '${j[k]}' : '';

int _i(Map<String, Object?> j, String k) {
  final Object? v = j[k];
  return v is num ? v.toInt() : 0;
}

bool _b(Map<String, Object?> j, String k) => j[k] == true;

double _d(Map<String, Object?> j, String k) {
  final Object? v = j[k];
  return v is num ? v.toDouble() : 0;
}

int? _ni(Map<String, Object?> j, String k) {
  final Object? v = j[k];
  return v is num ? v.toInt() : null;
}

List<String> _l(Map<String, Object?> j, String k) {
  final Object? v = j[k];
  return v is List ? <String>[for (final Object? x in v) '$x'] : <String>[];
}

Map<String, int> _tools(Map<String, Object?> j) {
  final Object? v = j['tools'];
  return v is Map
      ? <String, int>{
          for (final MapEntry<dynamic, dynamic> e in v.entries)
            if (e.value is int) '${e.key}': e.value as int,
        }
      : <String, int>{};
}

Usage _usage(Map<String, Object?> j) {
  final Object? v = j['usage'];
  return v is Map ? Usage.fromJson(v.cast<String, Object?>()) : const Usage();
}

int _ctx(Map<String, Object?> j, String k) {
  final Object? v = j['context'];
  return v is Map ? _i(v.cast<String, Object?>(), k) : 0;
}

Map<String, Object?> _entry(Map<String, Object?> j) {
  final Object? v = j['entry'];
  return v is Map ? v.cast<String, Object?>() : <String, Object?>{};
}

typedef _RowBuilder = LedgerRow Function(Map<String, Object?> j, DateTime? ts);

LedgerRow _rowFromJson(Map<String, Object?> j) {
  final DateTime? ts = DateTime.tryParse('${j['ts']}');
  final _RowBuilder build = _rowBuilders[j['kind']] ?? _unknownRow;
  return build(j, ts);
}

LedgerRow _unknownRow(Map<String, Object?> j, DateTime? ts) =>
    LedgerRow.unknown(ts: ts, raw: <String, Object?>{...j}..remove('ts'));

LedgerRow _watchdogRow(Map<String, Object?> j, DateTime? ts) {
  if (j['limit'] == 'gate') {
    return LedgerRow.gateWatchdog(
      ts: ts,
      key: _s(j, 'key'),
      gate: _s(j, 'gate'),
      seconds: _i(j, 'seconds'),
    );
  }
  return LedgerRow.watchdog(
    ts: ts,
    key: _s(j, 'key'),
    role: _s(j, 'role'),
    limit: _s(j, 'limit'),
    session: _s(j, 'session'),
  );
}

LedgerRow _agentRow(Map<String, Object?> j, DateTime? ts) => LedgerRow.agent(
  ts: ts,
  launch: _s(j, 'launch'),
  key: _s(j, 'key'),
  role: _s(j, 'role'),
  rung: _i(j, 'rung'),
  attempt: _i(j, 'attempt'),
  model: _s(j, 'model'),
  effort: _s(j, 'effort'),
  session: _s(j, 'session'),
  subtype: _s(j, 'subtype'),
  status: j['status'] as String?,
  turns: _i(j, 'turns'),
  durationMs: _i(j, 'duration_ms'),
  usage: _usage(j),
  costUsd: _d(j, 'cost_usd'),
  calls: _i(j, 'calls'),
  firstContext: _ctx(j, 'first'),
  peakContext: _ctx(j, 'peak'),
  tools: _tools(j),
  denials: _l(j, 'denials'),
  reconciled: !j.containsKey('turns'),
);

final Map<String, _RowBuilder> _rowBuilders = <String, _RowBuilder>{
  'run_start': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.runStart(ts: ts),
  'run_end': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.runEnd(ts: ts, exit: _ni(j, 'exit')),
  'interrupted': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.interrupted(ts: ts, key: _s(j, 'key')),
  'launch': (Map<String, Object?> j, DateTime? ts) => LedgerRow.launch(
    ts: ts,
    key: _s(j, 'key'),
    role: _s(j, 'role'),
    rung: _i(j, 'rung'),
    attempt: _i(j, 'attempt'),
    model: _s(j, 'model'),
    effort: _s(j, 'effort'),
    session: _s(j, 'session'),
    launch: _s(j, 'launch'),
  ),
  'watchdog': _watchdogRow,
  'sleep': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.sleep(ts: ts, key: _s(j, 'key'), seconds: _i(j, 'seconds')),
  'override': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.override(ts: ts, key: _s(j, 'key'), reason: _s(j, 'reason')),
  'pass': (Map<String, Object?> j, DateTime? ts) => LedgerRow.pass(
    ts: ts,
    key: _s(j, 'key'),
    rung: _i(j, 'rung'),
    lastFailure: j['last_failure'] as String?,
  ),
  'no_progress': (Map<String, Object?> j, DateTime? ts) => LedgerRow.noProgress(
    ts: ts,
    key: _s(j, 'key'),
    rung: _i(j, 'rung'),
    fingerprint: _s(j, 'fingerprint'),
    action: _s(j, 'action'),
  ),
  'agent': _agentRow,
  'gate': (Map<String, Object?> j, DateTime? ts) => LedgerRow.gate(
    ts: ts,
    gate: _s(j, 'gate'),
    key: _s(j, 'key'),
    ok: _b(j, 'ok'),
    exit: _i(j, 'exit'),
    summary: _s(j, 'summary'),
    seconds: _i(j, 'seconds'),
    packagesRun: _ni(j, 'packages_run'),
    packagesCached: _ni(j, 'packages_cached'),
  ),
  'mutation': (Map<String, Object?> j, DateTime? ts) => LedgerRow.mutation(
    ts: ts,
    key: _s(j, 'key'),
    hunksTried: _i(j, 'hunks_tried'),
    survivors: _i(j, 'survivors'),
    seconds: _i(j, 'seconds'),
    skipped: (j['skipped'] as num?)?.toInt() ?? 0,
    notes: _l(j, 'notes'),
  ),
  'halt': (Map<String, Object?> j, DateTime? ts) => LedgerRow.halt(
    ts: ts,
    where: _s(j, 'where'),
    reason: _s(j, 'reason'),
    step: _s(j, 'step'),
    infra: _b(j, 'infra'),
  ),
  'ruling': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.ruling(ts: ts, step: _s(j, 'step'), verdict: _s(j, 'verdict')),
  'verdict': (Map<String, Object?> j, DateTime? ts) => LedgerRow.verdict(
    ts: ts,
    stage: _s(j, 'stage'),
    id: _s(j, 'id'),
    refuted: _b(j, 'refuted'),
    source: _s(j, 'source'),
    category: _s(j, 'category'),
    title: _s(j, 'title'),
    file: _s(j, 'file'),
    rule: _s(j, 'rule'),
  ),
  'deferred': (Map<String, Object?> j, DateTime? ts) => LedgerRow.deferred(
    ts: ts,
    stage: _s(j, 'stage'),
    id: _s(j, 'id'),
    reason: _s(j, 'reason'),
    rule: _s(j, 'rule'),
    file: _s(j, 'file'),
  ),
  'lesson_dropped': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.lessonDropped(
        ts: ts,
        reason: _s(j, 'reason'),
        entry: _entry(j),
      ),
  'retry': (Map<String, Object?> j, DateTime? ts) => LedgerRow.retry(
    ts: ts,
    what: _s(j, 'what'),
    attempts: _i(j, 'attempts'),
    seconds: _i(j, 'seconds'),
  ),
  'reverted': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.reverted(ts: ts, paths: _l(j, 'paths')),
  'redacted': (Map<String, Object?> j, DateTime? ts) =>
      LedgerRow.redacted(ts: ts, where: _s(j, 'where'), names: _l(j, 'names')),
  'amendment': (Map<String, Object?> j, DateTime? ts) => LedgerRow.amendment(
    ts: ts,
    step: _s(j, 'step'),
    sha: _s(j, 'sha'),
    summary: _s(j, 'summary'),
  ),
  'warning': (Map<String, Object?> j, DateTime? ts) => LedgerRow.warning(
    ts: ts,
    where: _s(j, 'where'),
    message: _s(j, 'message'),
  ),
};
