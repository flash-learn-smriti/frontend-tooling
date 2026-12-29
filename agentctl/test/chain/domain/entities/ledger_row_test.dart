import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:test/test.dart';

void main() {
  test('kind names each variant with its ledger kind string', () {
    const List<(LedgerRow, Object?)> rows = <(LedgerRow, Object?)>[
      (LedgerRow.runStart(), 'run_start'),
      (LedgerRow.runEnd(), 'run_end'),
      (LedgerRow.interrupted(key: 'k'), 'interrupted'),
      (
        LedgerRow.launch(
          key: 'k',
          role: 'r',
          rung: 1,
          attempt: 1,
          model: 'm',
          effort: 'e',
          session: 's',
          launch: 'l',
        ),
        'launch',
      ),
      (
        LedgerRow.watchdog(key: 'k', role: 'r', limit: 'idle', session: 's'),
        'watchdog',
      ),
      (LedgerRow.gateWatchdog(key: 'k', gate: 'g', seconds: 1), 'watchdog'),
      (LedgerRow.sleep(key: 'k', seconds: 1), 'sleep'),
      (LedgerRow.override(key: 'k', reason: 'r'), 'override'),
      (LedgerRow.pass(key: 'k', rung: 1), 'pass'),
      (
        LedgerRow.noProgress(key: 'k', rung: 1, fingerprint: 'f', action: 'a'),
        'no_progress',
      ),
      (
        LedgerRow.agent(
          launch: 'l',
          key: 'k',
          role: 'r',
          rung: 1,
          attempt: 1,
          model: 'm',
          effort: 'e',
          session: 's',
          subtype: 'x',
        ),
        'agent',
      ),
      (
        LedgerRow.gate(gate: 'g', ok: true, exit: 0, summary: 's', seconds: 1),
        'gate',
      ),
      (
        LedgerRow.mutation(key: 'k', hunksTried: 1, survivors: 0, seconds: 1),
        'mutation',
      ),
      (LedgerRow.halt(where: 'w', reason: 'r', step: 's'), 'halt'),
      (LedgerRow.ruling(step: 's', verdict: 'v'), 'ruling'),
      (
        LedgerRow.verdict(stage: 's', id: 'i', refuted: false, source: 'x'),
        'verdict',
      ),
      (LedgerRow.deferred(stage: 's', id: 'i', reason: 'r'), 'deferred'),
      (
        LedgerRow.lessonDropped(reason: 'r', entry: <String, Object?>{}),
        'lesson_dropped',
      ),
      (LedgerRow.retry(what: 'w', attempts: 1, seconds: 1), 'retry'),
      (LedgerRow.reverted(paths: <String>[]), 'reverted'),
      (LedgerRow.redacted(where: 'w', names: <String>[]), 'redacted'),
      (LedgerRow.amendment(step: 's', sha: 'x', summary: 's'), 'amendment'),
      (LedgerRow.warning(where: 'w', message: 'm'), 'warning'),
      (
        LedgerRow.unknown(raw: <String, Object?>{'kind': 'brand_new'}),
        'brand_new',
      ),
      (LedgerRow.unknown(raw: <String, Object?>{}), null),
    ];
    for (final (LedgerRow row, Object? kind) in rows) {
      expect(row.toJson()['kind'], kind, reason: row.toString());
    }
  });
}
