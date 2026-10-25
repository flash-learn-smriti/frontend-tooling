import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show Halt;
import 'package:test/test.dart';

import '../../../support/run_unit.dart';

const _history = '/state/history.jsonl';

const _stream =
    '{"type":"assistant","message":{"id":"m1","usage":{"input_tokens":100,'
    '"output_tokens":40,"cache_read_input_tokens":60},"content":[]}}\n'
    '{"type":"assistant","message":{"id":"m2","usage":{"input_tokens":10,'
    '"output_tokens":20},"content":[]}}\n';

String _chain(int n, int tokens) =>
    '{"topic": "t", "chain": $n, "tokens": $tokens, "cost_usd": 0}\n';

Map<String, Object?> _launch(String session, {String? id}) => {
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

Map<String, Object?> _agent(String session, String launch, Usage usage) => {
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

  test('tokenBudget is null with one chain on record and 10 times the median, '
      '30000, with chains of 1000, 3000 and 9000 tokens (A12)', () {
    u.files.write(_history, _chain(1, 1000));
    expect(BudgetGuard.tokenBudget(_history, files: u.files), isNull);

    u.files.write(
      _history,
      _chain(1, 1000) + _chain(2, 3000) + _chain(3, 9000),
    );
    expect(BudgetGuard.tokenBudget(_history, files: u.files), 30000);
  });

  test("checkBudget throws 'token budget exceeded' once the ledger's usage "
      'passes the history budget, and does nothing without history (A12)', () {
    u.ledger.record(
      LedgerRow.fromJson(_agent('s1', 'l1', const Usage(input: 150))),
    );
    expect(() => guard.checkBudget('01-01/red'), returnsNormally);

    u.files.write(_history, _chain(1, 10) + _chain(2, 10));
    expect(
      () => guard.checkBudget('01-01/red'),
      throwsA(
        isA<Halt>()
            .having((h) => h.where, 'where', '01-01/red')
            .having(
              (h) => h.reason,
              'reason',
              startsWith('token budget exceeded: 150 > 100'),
            ),
      ),
    );
  });

  test('reconcileLedger gives a launch with a transcript and no agent row one '
      'interrupted agent row that spent counts, and a second reconcile adds '
      'none (A12)', () {
    u.ledger.record(LedgerRow.fromJson(_launch('s1')));
    transcript('s1', _stream);

    guard.reconcileLedger();
    final runs = u.ledger.agentRows.toList();
    expect(runs, hasLength(1));
    expect(runs.single.subtype, 'interrupted');
    expect(runs.single.key, '01-01/red');
    expect(runs.single.role, 'test-writer');
    expect(runs.single.rung, 1);
    expect(runs.single.session, 's1');
    expect(u.ledger.usage.total, 230);
    expect(guard.spent('01-01/red'), 230);

    guard.reconcileLedger();
    expect(u.ledger.agentRows, hasLength(1));
  });

  test('reconcileLedger leaves a launch with an agent row, or with no '
      'transcript, alone (A12)', () {
    u.ledger
      ..record(LedgerRow.fromJson(_launch('s1')))
      ..record(LedgerRow.fromJson(_agent('s1', 'l-s1', const Usage(input: 5))))
      ..record(LedgerRow.fromJson(_launch('s2')));
    transcript('s1', _stream);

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
    transcript('s1', _stream);

    guard.reconcileLedger();

    final interrupted = u.ledger.agentRows.last;
    expect(interrupted.subtype, 'interrupted');
    expect(interrupted.usage.total, 30);
  });

  test("tooBig is a deferrable Halt 'step too big: <why>' at the step, not "
      "exhausted, whose details carry the gate's feedback (A12)", () {
    final gate = GateOutcome(1, {'ok': false}, '{}');

    final halt = guard.tooBig(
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
}
