import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:test/test.dart';

import '../../../support/run_unit.dart';

const String _kHistory = '/state/history.jsonl';

const String _kStream =
    '{"type":"assistant","message":{"id":"m1","usage":{"input_tokens":100,'
    '"output_tokens":40,"cache_read_input_tokens":60},"content":[]}}\n'
    '{"type":"assistant","message":{"id":"m2","usage":{"input_tokens":10,'
    '"output_tokens":20},"content":[]}}\n';

String _chain(int n, int tokens) =>
    '{"topic": "t", "chain": $n, "tokens": $tokens, "cost_usd": 0}\n';

Map<String, Object?> _launch(String session, {String? id}) => <String, Object?>{
  'kind': 'launch',
  'key': '01-01/red',
  'role': 'test-writer',
  'rung': 1,
  'attempt': 1,
  'model': 'sonnet',
  'effort': 'low',
  'session': session,
  'launch': id ?? 'l-$session',
};

Map<String, Object?> _agent(String session, String launch, Usage usage) =>
    <String, Object?>{
      'kind': 'agent',
      'key': '01-01/red',
      'session': session,
      'launch': launch,
      'usage': usage.toJson(),
    };

void main() {
  late RunUnit u;
  late BudgetGuard guard;

  setUp(() {
    u = RunUnit();
    guard = BudgetGuard(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      ledger: u.ledger,
    );
  });

  void transcript(String session, String text) =>
      u.files.write(u.paths.log(session), text);

  test('tokenBudget is null with one chain on record, else 10 times the median (A12)', () {
    u.files.write(_kHistory, _chain(1, 1000));
    expect(BudgetGuard.tokenBudget(_kHistory, files: u.files), isNull);

    u.files.write(
      _kHistory,
      _chain(1, 1000) + _chain(2, 3000) + _chain(3, 9000),
    );
    expect(BudgetGuard.tokenBudget(_kHistory, files: u.files), 30000);
  });

  test("checkBudget throws 'token budget exceeded' past the history budget, else passes (A12)", () {
    u.ledger.record(
      LedgerRow.fromJson(_agent('s1', 'l1', const Usage(input: 150))),
    );
    expect(() => guard.checkBudget('01-01/red'), returnsNormally);

    u.files.write(_kHistory, _chain(1, 10) + _chain(2, 10));
    expect(
      () => guard.checkBudget('01-01/red'),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01/red')
            .having(
              (Halt h) => h.reason,
              'reason',
              startsWith('token budget exceeded: 150 > 100'),
            ),
      ),
    );
  });

  test('reconcileLedger records a transcript-only launch as one interrupted row, idempotently (A12)', () {
    u.ledger.record(LedgerRow.fromJson(_launch('s1')));
    transcript('s1', _kStream);

    guard.reconcileLedger();
    final List<AgentRow> runs = u.ledger.agentRows.toList();
    expect(runs, hasLength(1));
    expect(runs.single.subtype, 'interrupted');
    expect(runs.single.key, '01-01/red');
    expect(runs.single.role, 'test-writer');
    expect(runs.single.rung, 1);
    expect(runs.single.session, 's1');
    expect(u.ledger.usage.total, 230);
    expect(guard.spent('01-01/red'), 176);

    guard.reconcileLedger();
    expect(u.ledger.agentRows, hasLength(1));
  });

  test('reconcileLedger prices an interrupted run at Sonnet 5.5 list, less earlier rows (W78)', () {
    const String stream =
        '{"type":"assistant","message":{"id":"m1","model":"claude-sonnet-5-5",'
        '"usage":{"input_tokens":100,"output_tokens":40,'
        '"cache_read_input_tokens":60},"content":[]}}\n'
        '{"type":"assistant","message":{"id":"m2","model":"claude-sonnet-5-5",'
        '"usage":{"input_tokens":10,"output_tokens":20},"content":[]}}\n';
    u.ledger
      ..record(LedgerRow.fromJson(_launch('s1', id: 'first')))
      ..record(
        LedgerRow.fromJson(<String, Object?>{
          ..._agent('s1', 'first', const Usage(input: 100)),
          'cost_usd': 0.0002,
        }),
      )
      ..record(LedgerRow.fromJson(_launch('s1', id: 'second')));
    transcript('s1', stream);

    guard.reconcileLedger();

    expect(u.ledger.agentRows.last.costUsd, closeTo(0.000826 - 0.0002, 1e-12));
  });

  test('reconcileLedger leaves a launch with an agent row, or with no '
      'transcript, alone (A12)', () {
    u.ledger
      ..record(LedgerRow.fromJson(_launch('s1')))
      ..record(LedgerRow.fromJson(_agent('s1', 'l-s1', const Usage(input: 5))))
      ..record(LedgerRow.fromJson(_launch('s2')));
    transcript('s1', _kStream);

    guard.reconcileLedger();

    expect(u.ledger.agentRows, hasLength(1));
    expect(u.ledger.usage.total, 5);
  });

  test('a second launch of a session is charged only the transcript usage '
      'earlier rows did not cover (A12)', () {
    u.ledger
      ..record(LedgerRow.fromJson(_launch('s1', id: 'first')))
      ..record(
        LedgerRow.fromJson(
          _agent(
            's1',
            'first',
            const Usage(input: 100, output: 40, cacheRead: 60),
          ),
        ),
      )
      ..record(LedgerRow.fromJson(_launch('s1', id: 'second')));
    transcript('s1', _kStream);

    guard.reconcileLedger();

    final AgentRow interrupted = u.ledger.agentRows.last;
    expect(interrupted.subtype, 'interrupted');
    expect(interrupted.usage.total, 30);
  });

  test("tooBig is a deferrable, non-exhausted 'step too big' Halt with gate feedback (A12)", () {
    final GateOutcome gate = GateOutcome(1, <String, Object?>{
      'ok': false,
    }, '{}');

    final Halt halt = guard.tooBig(
      '01-01/green',
      '01-01',
      'over budget twice',
      gate,
    );

    expect(halt.where, '01-01/green');
    expect(halt.reason, 'step too big: over budget twice');
    expect(halt.step, '01-01');
    expect(halt.deferrable, isTrue);
    expect(halt.exhausted, isFalse);
    expect(halt.details, contains('Last gate result:'));
    expect(halt.details, contains(gate.feedback));
  });

  group('cache read weight', () {
    BudgetGuard guardWith(Budgets budgets) {
      u = RunUnit(budgets: budgets);
      return BudgetGuard(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        ledger: u.ledger,
      );
    }

    void record(Usage usage) => u.ledger.record(
      LedgerRow.fromJson(<String, Object?>{
        'kind': 'agent',
        'key': '01-01/green',
        'session': 's',
        'launch': 'l-${u.ledger.agentRows.length}',
        'subtype': 'success',
        'usage': usage.toJson(),
      }),
    );

    test('spent counts cache reads at the default weight of a tenth (F1)', () {
      final BudgetGuard g = guardWith(const Budgets());
      record(const Usage(input: 100, output: 50, cacheRead: 1000000));
      expect(g.spent('01-01/green'), 100150);
    });

    test('spent counts cache reads at the configured weight (F1)', () {
      final BudgetGuard g = guardWith(const Budgets(cacheReadWeight: 0.5));
      record(
        const Usage(input: 10, output: 20, cacheRead: 1000, cacheWrite: 30),
      );
      expect(g.spent('01-01/green'), 10 + 20 + 30 + 500);
    });

    test(
      'a weight of 1 counts every token fully, 0 ignores cache reads (F1)',
      () {
        BudgetGuard g = guardWith(const Budgets(cacheReadWeight: 1));
        record(const Usage(input: 1, output: 2, cacheRead: 300, cacheWrite: 4));
        expect(g.spent('01-01/green'), 307);

        g = guardWith(const Budgets(cacheReadWeight: 0));
        record(const Usage(input: 1, output: 2, cacheRead: 300, cacheWrite: 4));
        expect(g.spent('01-01/green'), 7);
      },
    );

    test('the ledger total stays raw whatever the weight (F1)', () {
      final BudgetGuard g = guardWith(const Budgets());
      record(const Usage(input: 100, cacheRead: 900));
      expect(u.ledger.usage.total, 1000);
      expect(g.spent('01-01/green'), 190);
    });
  });

  {
    void run(String key, int tokens) => u.ledger.record(
      LedgerRow.fromJson(<String, Object?>{
        'kind': 'agent',
        'key': key,
        'session': 's',
        'launch': 'l-$tokens',
        'subtype': tokens == 7 ? 'budget_exceeded' : 'success',
        'usage': Usage(input: tokens).toJson(),
      }),
    );

    void later() => u.clock.advance(const Duration(minutes: 1));

    test("spent counts only the key's runs after its step's newest human "
        'commit (A23)', () {
      run('01-01/green', 100);
      later();
      u.commit('h0', '01-01', 'human', time: u.clock.now());
      later();
      run('01-01/green', 20);
      later();
      u.commit('h1', '01-01', 'human', time: u.clock.now());
      later();
      run('01-01/green', 3);
      run('01-01/red', 500);

      expect(guard.spent('01-01/green'), 3);
    });

    test('runs leaves out the overruns before that human commit (A23)', () {
      run('01-01/green', 7);
      later();
      u.commit('h1', '01-01', 'human', time: u.clock.now());
      later();
      run('01-01/green', 5);

      final List<AgentRow> rows = guard.runs('01-01/green').toList();
      expect(rows.map((AgentRow r) => r.subtype), <String>['success']);
      expect(rows.single.usage.total, 5);
    });

    test('a run without a ts counts as older than the human commit (A23)', () {
      u.files.write(
        u.ledger.path,
        '{"kind":"agent","key":"01-01/green","session":"s","launch":"l1",'
        '"usage":${jsonEncode(const Usage(input: 40).toJson())}}\n',
      );
      expect(guard.spent('01-01/green'), 40);

      u.commit('h1', '01-01', 'human', time: u.clock.now());

      expect(guard.spent('01-01/green'), 0);
      expect(guard.runs('01-01/green'), isEmpty);
    });

    test('a human commit of another step resets nothing (A23)', () {
      run('01-01/green', 100);
      later();
      u.commit('h1', '01-02', 'human', time: u.clock.now());
      later();
      run('01-01/green', 20);

      expect(guard.spent('01-01/green'), 120);
    });

    test('with no human commit every run of the key counts (A23)', () {
      run('01-01/green', 100);
      later();
      u.commit('g1', '01-01', 'green', time: u.clock.now());
      u.commit('h1', '01-01', 'human');
      later();
      run('01-01/green', 20);
      run('01-01/red', 500);

      expect(guard.spent('01-01/green'), 120);
      expect(guard.runs('01-01/green'), hasLength(2));
    });
  }
}
