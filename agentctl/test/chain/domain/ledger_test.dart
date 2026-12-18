import 'dart:convert';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:test/test.dart';

import '../../support/fake_clock.dart';

const String _kPath = '/run/chain-01.jsonl';

void main() {
  late MemoryFileStore files;
  late Ledger ledger;

  setUp(() {
    files = MemoryFileStore();
    ledger = Ledger(_kPath, files: files, clock: FakeClock());
  });

  String raw() => files.read(_kPath).fold((_) => '', (String t) => t);

  AgentRow agent({
    String key = '01-01/green',
    Usage usage = const Usage(input: 1, output: 2, cacheRead: 3, cacheWrite: 4),
    double costUsd = 0.5,
  }) => LedgerRow.agent(
    launch: 'l1',
    key: key,
    role: 'implementer',
    rung: 1,
    attempt: 1,
    model: 'sonnet',
    effort: 'medium',
    session: 's',
    subtype: 'success',
    usage: usage,
    costUsd: costUsd,
  ) as AgentRow;

  group('Ledger rows', () {
    test("record writes ts from the clock first, then the row's keys, "
        'one compact line with a newline (A6)', () {
      ledger.record(const LedgerRow.sleep(key: 'k', seconds: 5));
      expect(
        raw(),
        '{"ts":"2026-01-01T00:00:00.000Z","kind":"sleep","key":"k",'
        '"seconds":5}\n',
      );
      ledger.record(const LedgerRow.runStart());
      expect(
        raw().split('\n')[1],
        '{"ts":"2026-01-01T00:00:00.000Z","kind":"run_start"}',
      );
    });

    test('rows reads back what record wrote as equal rows with ts set '
        '(A10)', () {
      final DateTime at = DateTime.utc(2026);
      for (final LedgerRow row in <LedgerRow>[
        const LedgerRow.runStart(),
        const LedgerRow.sleep(key: 'k', seconds: 5),
        agent(),
      ]) {
        ledger.record(row);
      }
      expect(ledger.rows(), <LedgerRow>[
        LedgerRow.runStart(ts: at),
        LedgerRow.sleep(ts: at, key: 'k', seconds: 5),
        agent().copyWith(ts: at),
      ]);
    });

    test('rows skips a half-written last line and counts it in '
        'skippedLines (A10)', () {
      ledger.record(const LedgerRow.sleep(key: 'k', seconds: 5));
      files.write(
        _kPath,
        '${raw()}{"ts":"2026-01-01T00:00:00.000Z","kind":"sl',
      );
      final List<LedgerRow> rows = ledger.rows();
      expect(rows, <LedgerRow>[
        LedgerRow.sleep(ts: DateTime.utc(2026), key: 'k', seconds: 5),
      ]);
      expect(ledger.skippedLines, 1);
    });

    test('agentRows yields only agent rows and usage sums their usage '
        '(A10)', () {
      ledger
        ..record(const LedgerRow.runStart())
        ..record(agent())
        ..record(const LedgerRow.sleep(key: 'k', seconds: 5))
        ..record(agent(key: '01-02/green', usage: const Usage(input: 10)));
      expect(ledger.agentRows.map((AgentRow r) => r.key), <String>[
        '01-01/green',
        '01-02/green',
      ]);
      expect(
        ledger.usage,
        const Usage(input: 11, output: 2, cacheRead: 3, cacheWrite: 4),
      );
    });

    test('costUsd and sleptSeconds sum over rows written with record '
        '(A10)', () {
      ledger
        ..record(agent())
        ..record(agent(key: '01-02/green', costUsd: 0.25))
        ..record(const LedgerRow.sleep(key: 'k', seconds: 5))
        ..record(const LedgerRow.sleep(key: 'k', seconds: 7))
        ..record(const LedgerRow.runStart());
      expect(ledger.costUsd, 0.75);
      expect(ledger.sleptSeconds, 12);
    });

    test('a prober launch and the probe gate round-trip under the '
        '<step>/probe key (#904)', () {
      const AgentRow probe = LedgerRow.agent(
        launch: 'l2',
        key: '01-01/probe',
        role: 'prober',
        rung: 1,
        attempt: 1,
        model: 'sonnet',
        effort: 'medium',
        session: 's2',
        subtype: 'success',
        usage: Usage(input: 7),
        costUsd: 0.2,
      ) as AgentRow;
      ledger
        ..record(probe)
        ..record(
          const LedgerRow.gate(
            gate: 'probe',
            ok: false,
            exit: 1,
            summary: 'probe failed',
            seconds: 9,
            key: '01-01/probe',
          ),
        );
      expect(ledger.rows(), <LedgerRow>[
        probe.copyWith(ts: DateTime.utc(2026)),
        LedgerRow.gate(
          ts: DateTime.utc(2026),
          gate: 'probe',
          ok: false,
          exit: 1,
          summary: 'probe failed',
          seconds: 9,
          key: '01-01/probe',
        ),
      ]);
    });

    test('prober launches count in agentRows, usage and costUsd '
        'alongside the real runs (#904)', () {
      ledger
        ..record(agent())
        ..record(
          const LedgerRow.agent(
            launch: 'l2',
            key: '01-01/probe',
            role: 'prober',
            rung: 1,
            attempt: 1,
            model: 'sonnet',
            effort: 'medium',
            session: 's2',
            subtype: 'success',
            usage: Usage(input: 7),
            costUsd: 0.25,
          ),
        );
      expect(
        ledger.agentRows.map((AgentRow r) => '${r.key}|${r.role}'),
        <String>['01-01/green|implementer', '01-01/probe|prober'],
      );
      expect(
        ledger.usage,
        const Usage(input: 8, output: 2, cacheRead: 3, cacheWrite: 4),
      );
      expect(ledger.costUsd, 0.75);
    });

    test('a line of an unknown kind is kept as an unknown row (A10)', () {
      final Map<String, Object> line = <String, Object>{
        'ts': '2026-01-01T00:00:00.000Z',
        'kind': 'mystery',
        'x': 1,
      };
      files.write(_kPath, '${jsonEncode(line)}\n');
      final LedgerRow row = ledger.rows().single;
      expect(
        row,
        isA<UnknownRow>().having(
          (UnknownRow r) => r.raw,
          'raw',
          <String, Object>{...line}..remove('ts'),
        ),
      );
      expect(row.ts, DateTime.utc(2026));
      expect(ledger.skippedLines, 0);
    });
  });
}
