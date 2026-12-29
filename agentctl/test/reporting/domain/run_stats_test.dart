import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:test/test.dart';

final DateTime _kBase = DateTime.utc(2026, 10, 4, 8);

DateTime _at(int minutes) => _kBase.add(Duration(minutes: minutes));

void main() {
  group('runTimes', () {
    test('no records means no runs and no time', () {
      final RunTimes t = runTimes(const <LedgerRow>[]);
      expect(t.runs, 0);
      expect(t.active, Duration.zero);
      expect(t.halted, Duration.zero);
      expect(t.slept, Duration.zero);
    });

    test('records without a timestamp count their sleep but not a run', () {
      final RunTimes t = runTimes(const <LedgerRow>[
        LedgerRow.runStart(),
        LedgerRow.sleep(key: 'k', seconds: 60),
        LedgerRow.runEnd(),
      ]);
      expect(t.runs, 0);
      expect(t.active, Duration.zero);
      expect(t.halted, Duration.zero);
      expect(t.slept, const Duration(minutes: 1));
    });

    test('a run end with no run open is ignored and leaves no gap', () {
      final RunTimes t = runTimes(<LedgerRow>[
        LedgerRow.runEnd(ts: _at(10)),
        LedgerRow.runStart(ts: _at(20)),
        LedgerRow.runEnd(ts: _at(30)),
      ]);
      expect(t.runs, 1);
      expect(t.active, const Duration(minutes: 10));
      expect(t.halted, Duration.zero);
    });

    test('a run that starts the instant the last one ended adds no halted '
        'time', () {
      final RunTimes t = runTimes(<LedgerRow>[
        LedgerRow.runStart(ts: _at(0)),
        LedgerRow.runEnd(ts: _at(30)),
        LedgerRow.runStart(ts: _at(30)),
        LedgerRow.runEnd(ts: _at(45)),
      ]);
      expect(t.runs, 2);
      expect(t.halted, Duration.zero);
      expect(t.active, const Duration(minutes: 45));
    });

    test('halted time sums every gap between runs', () {
      final RunTimes t = runTimes(<LedgerRow>[
        LedgerRow.runStart(ts: _at(0)),
        LedgerRow.runEnd(ts: _at(10)),
        LedgerRow.runStart(ts: _at(20)),
        LedgerRow.runEnd(ts: _at(25)),
        LedgerRow.runStart(ts: _at(40)),
        LedgerRow.runEnd(ts: _at(45)),
      ]);
      expect(t.runs, 3);
      expect(t.halted, const Duration(minutes: 25));
      expect(t.active, const Duration(minutes: 20));
    });

    test('a run without a run end ends at its last record when now is not '
        'given', () {
      final RunTimes t = runTimes(<LedgerRow>[
        LedgerRow.runStart(ts: _at(0)),
        LedgerRow.interrupted(key: 'k', ts: _at(15)),
      ]);
      expect(t.runs, 1);
      expect(t.active, const Duration(minutes: 15));
    });

    test('now is ignored once the last run has ended', () {
      final RunTimes t = runTimes(<LedgerRow>[
        LedgerRow.runStart(ts: _at(0)),
        LedgerRow.runEnd(ts: _at(30)),
      ], now: _at(300));
      expect(t.active, const Duration(minutes: 30));
      expect(t.halted, Duration.zero);
    });

    test('sleeps add up across the ledger and come off the active time', () {
      final RunTimes t = runTimes(<LedgerRow>[
        LedgerRow.runStart(ts: _at(0)),
        LedgerRow.sleep(key: 'a', seconds: 60, ts: _at(1)),
        LedgerRow.sleep(key: 'b', seconds: 90, ts: _at(2)),
        LedgerRow.runEnd(ts: _at(10)),
      ]);
      expect(t.slept, const Duration(minutes: 2, seconds: 30));
      expect(t.active, const Duration(minutes: 7, seconds: 30));
    });

    test(
      'a sleep longer than the run spans leaves the active time at zero',
      () {
        final RunTimes t = runTimes(<LedgerRow>[
          LedgerRow.runStart(ts: _at(0)),
          LedgerRow.sleep(key: 'a', seconds: 600, ts: _at(2)),
          LedgerRow.runEnd(ts: _at(5)),
        ]);
        expect(t.runs, 1);
        expect(t.active, Duration.zero);
        expect(t.slept, const Duration(minutes: 10));
      },
    );
  });
}
