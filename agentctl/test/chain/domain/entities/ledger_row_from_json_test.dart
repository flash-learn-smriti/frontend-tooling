import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/usage.dart';
import 'package:test/test.dart';

final _ts = DateTime.utc(2026, 10, 14, 8, 30, 15);

/// The line the `Ledger` writes: `ts` first, then the row's own keys.
String _line(LedgerRow row) =>
    jsonEncode({'ts': _ts.toIso8601String(), ...row.toJson()});

Map<String, Object?> _decode(String line) =>
    (jsonDecode(line) as Map).cast<String, Object?>();

LedgerRow _read(LedgerRow row) => LedgerRow.fromJson(_decode(_line(row)));

void main() {
  test('every lifecycle row round-trips through toJson and fromJson with ts '
      'parsed (A10)', () {
    final rows = <LedgerRow>[
      LedgerRow.runStart(ts: _ts),
      LedgerRow.runEnd(ts: _ts),
      LedgerRow.runEnd(ts: _ts, exit: 75),
      LedgerRow.interrupted(ts: _ts, key: '01-02/green'),
      LedgerRow.launch(
        ts: _ts,
        key: '01-02/green',
        role: 'implementer',
        rung: 2,
        attempt: 1,
        model: 'sonnet',
        effort: 'high',
        session: 's-1',
        launch: 'l-1',
      ),
      LedgerRow.watchdog(
        ts: _ts,
        key: '01-02/green',
        role: 'implementer',
        limit: 'idle',
        session: 's-1',
      ),
      LedgerRow.gateWatchdog(
        ts: _ts,
        key: '01-02/green',
        gate: 'test',
        seconds: 600,
      ),
      LedgerRow.sleep(ts: _ts, key: '01-02/green', seconds: 30),
      LedgerRow.override(ts: _ts, key: '01-02/green', reason: 'flaky'),
      LedgerRow.pass(ts: _ts, key: '01-02/green', rung: 1),
      LedgerRow.pass(ts: _ts, key: '01-02/green', rung: 1, lastFailure: 'lint'),
      LedgerRow.noProgress(
        ts: _ts,
        key: '01-02/green',
        rung: 3,
        fingerprint: 'abc',
        action: 'escalate',
      ),
    ];
    for (final row in rows) {
      final read = _read(row);
      expect(read, row, reason: _line(row));
      expect(read.ts, _ts, reason: _line(row));
    }
    expect(_read(rows[6]), isA<GateWatchdogRow>());
    expect(_read(rows[5]), isA<WatchdogRow>());
  });

  test('a normal and a reconciled agent row round-trip, reconciled when the '
      'line has no turns key (A10)', () {
    const usage = Usage(input: 1, output: 2, cacheRead: 3, cacheWrite: 4);
    final normal = LedgerRow.agent(
      ts: _ts,
      launch: 'l-1',
      key: '01-02/green',
      role: 'implementer',
      rung: 2,
      attempt: 1,
      model: 'sonnet',
      effort: 'high',
      session: 's-1',
      subtype: 'success',
      turns: 12,
      durationMs: 34000,
      usage: usage,
      costUsd: 0.012,
      calls: 5,
      firstContext: 100,
      peakContext: 900,
      tools: const {'Read': 3, 'Edit': 1},
      denials: const ['rm -rf'],
    );
    final reconciled = LedgerRow.agent(
      ts: _ts,
      launch: 'l-2',
      key: '01-02/green',
      role: 'implementer',
      rung: 2,
      attempt: 1,
      model: 'sonnet',
      effort: 'high',
      session: 's-2',
      subtype: 'reconciled',
      usage: usage,
      calls: 5,
      reconciled: true,
    );
    final readNormal = _read(normal);
    expect(readNormal, normal);
    expect((readNormal as AgentRow).reconciled, isFalse);
    expect(readNormal.status, isNull);
    final readReconciled = _read(reconciled);
    expect(readReconciled, reconciled);
    expect((readReconciled as AgentRow).reconciled, isTrue);
    expect(readReconciled.turns, 0);
  });

  test('gate rows with and without the optional keys round-trip (A10)', () {
    final rows = <LedgerRow>[
      LedgerRow.gate(
        ts: _ts,
        gate: 'test',
        ok: true,
        exit: 0,
        summary: 'ok',
        seconds: 12,
      ),
      LedgerRow.gate(
        ts: _ts,
        gate: 'chain-gate',
        key: '01-02/green',
        ok: false,
        exit: 1,
        summary: '2 failed',
        seconds: 90,
        packagesRun: 4,
        packagesCached: 7,
      ),
    ];
    for (final row in rows) {
      expect(_read(row), row, reason: _line(row));
    }
    final bare = _read(rows.first) as GateRow;
    expect(bare.key, '');
    expect(bare.packagesRun, isNull);
    expect(bare.packagesCached, isNull);
  });

  test('halt, ruling, verdict, deferred, lesson_dropped, retry, reverted and '
      'redacted round-trip (A10)', () {
    final rows = <LedgerRow>[
      LedgerRow.halt(ts: _ts, where: 'green', reason: 'stuck', step: '01-02'),
      LedgerRow.halt(
        ts: _ts,
        where: 'green',
        reason: 'git down',
        step: '01-02',
        infra: true,
      ),
      LedgerRow.ruling(ts: _ts, step: '01-02', verdict: 'test_wrong'),
      LedgerRow.verdict(
        ts: _ts,
        stage: 'review',
        id: 'F1',
        refuted: true,
        source: 'arbiter',
      ),
      LedgerRow.deferred(
        ts: _ts,
        stage: 'review',
        id: 'F2',
        reason: 'out of scope',
      ),
      LedgerRow.lessonDropped(
        ts: _ts,
        reason: 'duplicate',
        entry: const {
          'rule': 'x',
          'n': 2,
          'tags': ['a'],
        },
      ),
      LedgerRow.retry(ts: _ts, what: 'git push', attempts: 3, seconds: 20),
      LedgerRow.reverted(ts: _ts, paths: const ['a.dart', 'b.dart']),
      LedgerRow.redacted(ts: _ts, where: 'log', names: const ['TOKEN']),
    ];
    for (final row in rows) {
      expect(_read(row), row, reason: _line(row));
    }
    expect((_read(rows[0]) as HaltRow).infra, isFalse);
    expect((_read(rows[1]) as HaltRow).infra, isTrue);
  });

  test('a missing or unknown kind yields unknown with the raw map minus ts, '
      'and encodes back to the same line (A10)', () {
    final unknownKind = <String, Object?>{
      'ts': _ts.toIso8601String(),
      'kind': 'brand_new',
      'x': 1,
      'nested': {
        'a': [1, 2],
      },
    };
    final missingKind = <String, Object?>{
      'ts': _ts.toIso8601String(),
      'x': 'y',
    };
    final numericKind = <String, Object?>{
      'ts': _ts.toIso8601String(),
      'kind': 7,
    };
    for (final line in [unknownKind, missingKind, numericKind]) {
      final row = LedgerRow.fromJson(line);
      final raw = {...line}..remove('ts');
      expect(row, LedgerRow.unknown(ts: _ts, raw: raw));
      expect(row.ts, _ts);
      expect(jsonEncode(row.toJson()), jsonEncode(raw));
    }
    expect(LedgerRow.fromJson(unknownKind).kind, 'brand_new');
    expect(LedgerRow.fromJson(missingKind).kind, '');
    expect(LedgerRow.fromJson(numericKind).kind, '7');
  });

  test('a row missing fields reads defaults instead of throwing: empty '
      'strings, zero ints, false bools, const Usage (A10)', () {
    expect(
      LedgerRow.fromJson({'kind': 'launch'}),
      const LedgerRow.launch(
        key: '',
        role: '',
        rung: 0,
        attempt: 0,
        model: '',
        effort: '',
        session: '',
        launch: '',
      ),
    );
    expect(
      LedgerRow.fromJson({'kind': 'gate'}),
      const LedgerRow.gate(
        gate: '',
        ok: false,
        exit: 0,
        summary: '',
        seconds: 0,
      ),
    );
    expect(
      LedgerRow.fromJson({'kind': 'agent', 'turns': 1}),
      const LedgerRow.agent(
        launch: '',
        key: '',
        role: '',
        rung: 0,
        attempt: 0,
        model: '',
        effort: '',
        session: '',
        subtype: '',
        turns: 1,
        usage: Usage(),
      ),
    );
    expect(LedgerRow.fromJson({'kind': 'run_end'}), const LedgerRow.runEnd());
    expect(
      LedgerRow.fromJson({'kind': 'reverted'}),
      const LedgerRow.reverted(paths: []),
    );
  });
}
