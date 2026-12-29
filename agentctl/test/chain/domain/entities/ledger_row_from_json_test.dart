import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/usage.dart';
import 'package:test/test.dart';

final DateTime _kTs = DateTime.utc(2026, 10, 14, 8, 30, 15);

String _line(LedgerRow row) => jsonEncode(<String, Object?>{
  'ts': _kTs.toIso8601String(),
  ...row.toJson(),
});

Map<String, Object?> _decode(String line) =>
    (jsonDecode(line) as Map<Object?, Object?>).cast<String, Object?>();

LedgerRow _read(LedgerRow row) => LedgerRow.fromJson(_decode(_line(row)));

void main() {
  test('every lifecycle row round-trips through toJson and fromJson with ts '
      'parsed (A10)', () {
    final List<LedgerRow> rows = <LedgerRow>[
      LedgerRow.runStart(ts: _kTs),
      LedgerRow.runEnd(ts: _kTs),
      LedgerRow.runEnd(ts: _kTs, exit: 75),
      LedgerRow.interrupted(ts: _kTs, key: '01-02/green'),
      LedgerRow.launch(
        ts: _kTs,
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
        ts: _kTs,
        key: '01-02/green',
        role: 'implementer',
        limit: 'idle',
        session: 's-1',
      ),
      LedgerRow.gateWatchdog(
        ts: _kTs,
        key: '01-02/green',
        gate: 'test',
        seconds: 600,
      ),
      LedgerRow.sleep(ts: _kTs, key: '01-02/green', seconds: 30),
      LedgerRow.override(ts: _kTs, key: '01-02/green', reason: 'flaky'),
      LedgerRow.pass(ts: _kTs, key: '01-02/green', rung: 1),
      LedgerRow.pass(
        ts: _kTs,
        key: '01-02/green',
        rung: 1,
        lastFailure: 'lint',
      ),
      LedgerRow.noProgress(
        ts: _kTs,
        key: '01-02/green',
        rung: 3,
        fingerprint: 'abc',
        action: 'escalate',
      ),
    ];
    for (final LedgerRow row in rows) {
      final LedgerRow read = _read(row);
      expect(read, row, reason: _line(row));
      expect(read.ts, _kTs, reason: _line(row));
    }
    expect(
      _read(rows[6]),
      isA<GateWatchdogRow>()
          .having((GateWatchdogRow r) => r.gate, 'gate', 'test')
          .having((GateWatchdogRow r) => r.seconds, 'seconds', 600),
    );
    expect(
      _read(rows[5]),
      isA<WatchdogRow>()
          .having((WatchdogRow r) => r.role, 'role', 'implementer')
          .having((WatchdogRow r) => r.limit, 'limit', 'idle')
          .having((WatchdogRow r) => r.session, 'session', 's-1'),
    );
  });

  test('a normal and a reconciled agent row round-trip, reconciled when the '
      'line has no turns key (A10)', () {
    const Usage usage = Usage(input: 1, output: 2, cacheRead: 3, cacheWrite: 4);
    final LedgerRow normal = LedgerRow.agent(
      ts: _kTs,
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
      tools: const <String, int>{'Read': 3, 'Edit': 1},
      denials: const <String>['rm -rf'],
    );
    final LedgerRow reconciled = LedgerRow.agent(
      ts: _kTs,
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
    final LedgerRow readNormal = _read(normal);
    expect(readNormal, normal);
    expect((readNormal as AgentRow).reconciled, isFalse);
    expect(readNormal.status, isNull);
    final LedgerRow readReconciled = _read(reconciled);
    expect(readReconciled, reconciled);
    expect((readReconciled as AgentRow).reconciled, isTrue);
    expect(readReconciled.turns, 0);
  });

  test('gate rows with and without the optional keys round-trip (A10)', () {
    final List<LedgerRow> rows = <LedgerRow>[
      LedgerRow.gate(
        ts: _kTs,
        gate: 'test',
        ok: true,
        exit: 0,
        summary: 'ok',
        seconds: 12,
      ),
      LedgerRow.gate(
        ts: _kTs,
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
    for (final LedgerRow row in rows) {
      expect(_read(row), row, reason: _line(row));
    }
    final GateRow bare = _read(rows.first) as GateRow;
    expect(bare.key, '');
    expect(bare.packagesRun, isNull);
    expect(bare.packagesCached, isNull);
  });

  test('a mutation row round-trips with hunks tried, survivors and seconds '
      'under snake_case keys', () {
    final LedgerRow row = LedgerRow.mutation(
      ts: _kTs,
      key: '01-02/mutation',
      hunksTried: 7,
      survivors: 2,
      seconds: 95,
    );
    expect(_read(row), row);
    expect(row.toJson()['kind'], 'mutation');
    expect(row.toJson(), <String, Object?>{
      'kind': 'mutation',
      'key': '01-02/mutation',
      'hunks_tried': 7,
      'survivors': 2,
      'seconds': 95,
    });
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'mutation'}),
      const LedgerRow.mutation(
        key: '',
        hunksTried: 0,
        survivors: 0,
        seconds: 0,
      ),
    );
  });

  test('a mutation row carries the skipped hunk count under skipped and '
      'omits it at zero (S3)', () {
    final LedgerRow row = LedgerRow.mutation(
      ts: _kTs,
      key: '01-02/mutation',
      hunksTried: 3,
      survivors: 1,
      seconds: 40,
      skipped: 2,
    );
    expect(_read(row), row);
    expect(row.toJson()['skipped'], 2);
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'mutation', 'skipped': 4}),
      const LedgerRow.mutation(
        key: '',
        hunksTried: 0,
        survivors: 0,
        seconds: 0,
        skipped: 4,
      ),
    );
  });

  test('a mutation row round-trips its reviewer notes under notes', () {
    final LedgerRow row = LedgerRow.mutation(
      ts: _kTs,
      key: '01-02/mutation',
      hunksTried: 3,
      survivors: 1,
      seconds: 40,
      notes: <String>['[01-02] first note', '[01-02] second\nmultiline'],
    );
    expect(row.toJson()['notes'], <String>[
      '[01-02] first note',
      '[01-02] second\nmultiline',
    ]);
    final MutationRow read = _read(row) as MutationRow;
    expect(read.notes, <String>[
      '[01-02] first note',
      '[01-02] second\nmultiline',
    ]);
    expect(read, row);
  });

  test('an old mutation row without notes parses with empty notes and '
      'omits notes when empty', () {
    final MutationRow old = LedgerRow.fromJson(<String, Object?>{
      'kind': 'mutation',
      'key': '01-02/mutation',
      'hunks_tried': 2,
      'survivors': 0,
      'seconds': 5,
    }) as MutationRow;
    expect(old.notes, isEmpty);
    expect(old.toJson().containsKey('notes'), isFalse);
  });

  test('halt, ruling, verdict, deferred, lesson_dropped, retry, reverted and '
      'redacted round-trip (A10)', () {
    final List<LedgerRow> rows = <LedgerRow>[
      LedgerRow.halt(ts: _kTs, where: 'green', reason: 'stuck', step: '01-02'),
      LedgerRow.halt(
        ts: _kTs,
        where: 'green',
        reason: 'git down',
        step: '01-02',
        infra: true,
      ),
      LedgerRow.ruling(ts: _kTs, step: '01-02', verdict: 'test_wrong'),
      LedgerRow.verdict(
        ts: _kTs,
        stage: 'review',
        id: 'F1',
        refuted: true,
        source: 'arbiter',
      ),
      LedgerRow.deferred(
        ts: _kTs,
        stage: 'review',
        id: 'F2',
        reason: 'out of scope',
      ),
      LedgerRow.lessonDropped(
        ts: _kTs,
        reason: 'duplicate',
        entry: const <String, Object?>{
          'rule': 'x',
          'n': 2,
          'tags': <String>['a'],
        },
      ),
      LedgerRow.retry(ts: _kTs, what: 'git push', attempts: 3, seconds: 20),
      LedgerRow.reverted(ts: _kTs, paths: const <String>['a.dart', 'b.dart']),
      LedgerRow.redacted(
        ts: _kTs,
        where: 'log',
        names: const <String>['TOKEN'],
      ),
    ];
    for (final LedgerRow row in rows) {
      expect(_read(row), row, reason: _line(row));
    }
    expect((_read(rows[0]) as HaltRow).infra, isFalse);
    expect((_read(rows[1]) as HaltRow).infra, isTrue);
  });

  test('a missing or unknown kind yields unknown, raw map minus ts, which round-trips '
      '(A10)', () {
    final Map<String, Object?> unknownKind = <String, Object?>{
      'ts': _kTs.toIso8601String(),
      'kind': 'brand_new',
      'x': 1,
      'nested': <String, List<int>>{
        'a': <int>[1, 2],
      },
    };
    final Map<String, Object?> missingKind = <String, Object?>{
      'ts': _kTs.toIso8601String(),
      'x': 'y',
    };
    final Map<String, Object?> numericKind = <String, Object?>{
      'ts': _kTs.toIso8601String(),
      'kind': 7,
    };
    for (final Map<String, Object?> line in <Map<String, Object?>>[
      unknownKind,
      missingKind,
      numericKind,
    ]) {
      final LedgerRow row = LedgerRow.fromJson(line);
      final Map<String, Object?> raw = <String, Object?>{...line}..remove('ts');
      expect(row, LedgerRow.unknown(ts: _kTs, raw: raw));
      expect(row.ts, _kTs);
      expect(row.toJson(), raw);
    }
    expect(LedgerRow.fromJson(unknownKind).toJson()['kind'], 'brand_new');
    expect(LedgerRow.fromJson(missingKind).toJson()['kind'], isNull);
    expect(LedgerRow.fromJson(numericKind).toJson()['kind'], 7);
  });

  test('a row missing fields reads defaults: empty strings, zero ints, false bools, '
      'const Usage (A10)', () {
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'launch'}),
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
      LedgerRow.fromJson(<String, Object?>{'kind': 'gate'}),
      const LedgerRow.gate(
        gate: '',
        ok: false,
        exit: 0,
        summary: '',
        seconds: 0,
      ),
    );
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'agent', 'turns': 1}),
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
      ),
    );
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'run_end'}),
      const LedgerRow.runEnd(),
    );
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'reverted'}),
      const LedgerRow.reverted(paths: <String>[]),
    );
  });

  test('a verdict line without the finding fields reads them as empty strings '
      '(#920)', () {
    final LedgerRow row = LedgerRow.fromJson(<String, Object?>{
      'kind': 'verdict',
      'stage': 'spec',
      'id': 'S1',
      'refuted': true,
      'source': '01-01',
    });
    expect(
      row,
      const LedgerRow.verdict(
        stage: 'spec',
        id: 'S1',
        refuted: true,
        source: '01-01',
      ),
    );
    expect(
      row,
      isA<VerdictRow>()
          .having((VerdictRow r) => r.category, 'category', '')
          .having((VerdictRow r) => r.title, 'title', '')
          .having((VerdictRow r) => r.file, 'file', '')
          .having((VerdictRow r) => r.rule, 'rule', ''),
    );
  });

  test(
    'a verdict with category, title, file and rule round-trips equal (#920)',
    () {
      final LedgerRow row = LedgerRow.verdict(
        ts: _kTs,
        stage: 'quality',
        id: 'Q1',
        refuted: false,
        source: 'B1',
        category: 'tests',
        title: 'T',
        file: 'a.dart',
        rule: 'judgment',
      );
      expect(_read(row), row, reason: _line(row));
      expect(
        _read(row),
        isA<VerdictRow>()
            .having((VerdictRow r) => r.category, 'category', 'tests')
            .having((VerdictRow r) => r.rule, 'rule', 'judgment'),
      );
    },
  );

  test('a warning row round-trips with where and message', () {
    final LedgerRow row = LedgerRow.warning(
      ts: _kTs,
      where: 'green',
      message: 'slow gate',
    );
    expect(_read(row), row, reason: _line(row));
    expect(
      _read(row),
      isA<WarningRow>().having(
        (WarningRow r) => r.message,
        'message',
        'slow gate',
      ),
    );
  });

  test('a bare warning or amendment line reads empty strings', () {
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'warning'}),
      const LedgerRow.warning(where: '', message: ''),
    );
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'amendment'}),
      const LedgerRow.amendment(step: '', sha: '', summary: ''),
    );
  });

  test('a watchdog line with limit gate reads as a gate watchdog and any other '
      'limit as a watchdog', () {
    expect(
      LedgerRow.fromJson(<String, Object?>{
        'kind': 'watchdog',
        'limit': 'gate',
        'key': 'k',
        'gate': 'test',
        'seconds': 5,
      }),
      const LedgerRow.gateWatchdog(key: 'k', gate: 'test', seconds: 5),
    );
    expect(
      LedgerRow.fromJson(<String, Object?>{
        'kind': 'watchdog',
        'limit': 'idle',
        'key': 'k',
        'role': 'r',
        'session': 's',
      }),
      const LedgerRow.watchdog(
        key: 'k',
        role: 'r',
        limit: 'idle',
        session: 's',
      ),
    );
  });

  test('pass, halt and lesson_dropped lines without their optional keys read '
      'the defaults', () {
    expect(
      LedgerRow.fromJson(<String, Object?>{
        'kind': 'pass',
        'key': 'k',
        'rung': 2,
      }),
      const LedgerRow.pass(key: 'k', rung: 2),
    );
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'halt'}),
      const LedgerRow.halt(where: '', reason: '', step: ''),
    );
    expect(
      LedgerRow.fromJson(<String, Object?>{'kind': 'lesson_dropped'}),
      const LedgerRow.lessonDropped(reason: '', entry: <String, Object?>{}),
    );
  });

  test('an agent line with malformed tools, context, usage, cost and denials '
      'reads them as defaults, and no turns key makes it reconciled', () {
    expect(
      LedgerRow.fromJson(<String, Object?>{
        'kind': 'agent',
        'tools': <String, Object?>{'Read': 3, 'Edit': 'x'},
        'context': 'bad',
        'usage': <int>[1],
        'cost_usd': 'x',
        'denials': 'x',
      }),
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
        tools: <String, int>{'Read': 3},
        reconciled: true,
      ),
    );
  });
}
