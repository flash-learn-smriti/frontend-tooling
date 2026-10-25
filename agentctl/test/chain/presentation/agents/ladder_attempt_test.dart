import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder_attempt.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show Halt;
import 'package:agentctl/src/orchestrator/roles.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _key = '01-01/green';

void main() {
  late RunUnit u;
  late MockAgentLauncher agents;
  late MockGateRunner gateRunner;
  late MockBudgetGuard guard;
  late List<GateOutcome> failures;
  late List<AgentRow> rows;

  setUpAll(() {
    registerFallbackValue(_spec());
    registerFallbackValue(GateOutcome(1, {}, ''));
  });

  setUp(() {
    u = RunUnit(budgets: const Budgets(overruns: 2));
    agents = MockAgentLauncher();
    gateRunner = MockGateRunner();
    guard = MockBudgetGuard();
    failures = [];
    rows = [];
    when(() => guard.runs(any())).thenAnswer((_) => rows);
    when(() => guard.tooBig(any(), any(), any(), any()))
        .thenReturn(Halt(_key, 'step too big: stub'));
  });

  LadderAttempt sut() => LadderAttempt(
    ctx: u.ctx,
    store: u.store,
    ledger: u.ledger,
    agents: agents,
    gateRunner: gateRunner,
    budgetGuard: guard,
  );

  void launches(AgentOutcome o) {
    when(
      () => agents.runAgent(
        any(),
        key: any(named: 'key'),
        rung: any(named: 'rung'),
        attempt: any(named: 'attempt'),
      ),
    ).thenAnswer((_) async => o);
  }

  void gate(int exit, [Map<String, Object?> json = const {'summary': 'red'}]) {
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => GateOutcome(exit, Map.of(json), ''));
  }

  Future<LadderResult?> run({Halt? Function(GateOutcome g)? haltIf}) =>
      sut().attempt(
        _spec(),
        key: _key,
        rung: const Rung(2, 'sonnet', 'high'),
        attempt: 1,
        gate: const ['gate'],
        step: '01-01',
        failures: failures,
        haltIf: haltIf,
      );

  AgentRow row(String subtype) => AgentRow(
    launch: 'l',
    key: _key,
    role: 'implementer',
    rung: 1,
    attempt: 1,
    model: 'sonnet',
    effort: 'high',
    session: 's',
    subtype: subtype,
  );

  test('a passing gate records a pass row with key, rung and the last '
      "failure's summary, and returns that rung (A12)", () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'success'));
    gate(0);
    failures.add(GateOutcome(1, {'summary': 'earlier red'}, ''));

    final result = await run();

    expect(result, const LadderResult(rung: 2));
    final pass = u.ledger.rows().single as PassRow;
    expect(pass.key, _key);
    expect(pass.rung, 2);
    expect(pass.lastFailure, 'earlier red');
  });

  test('a budget_exceeded attempt below the overrun limit adds agent_budget '
      'to the failure and does not halt; an interrupted run is not an '
      'overrun (A12)', () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'budget_exceeded'));
    gate(1);
    rows
      ..add(row('budget_exceeded'))
      ..add(row('interrupted'));

    final result = await run();

    expect(result, isNull);
    expect(failures, hasLength(1));
    expect(
      failures.single.json['agent_budget'],
      'The previous attempt was stopped at its 500000-token limit before it '
      'finished.',
    );
    verifyNever(() => guard.tooBig(any(), any(), any(), any()));
  });

  test('at budgets.overruns budget_exceeded runs it throws tooBig naming '
      'the runs and the run limit (A12)', () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'budget_exceeded'));
    gate(1);
    rows
      ..add(row('budget_exceeded'))
      ..add(row('budget_exceeded'));

    await expectLater(
      run(),
      throwsA(
        isA<Halt>().having((h) => h.reason, 'reason', 'step too big: stub'),
      ),
    );
    verify(
      () => guard.tooBig(
        _key,
        '01-01',
        '2 runs went over the 500000-token run limit',
        any(),
      ),
    ).called(1);
    expect(failures, isEmpty);
  });

  test(
    'a non-arbitrated test_dispute whose gate fails adds its summary and '
    'notes under agent_dispute and records the agent as the last (A12)',
    () async {
      const outcome = AgentOutcome(
        sessionId: 's',
        structured: {
          'status': 'test_dispute',
          'summary': 'the test is wrong',
          'notes': 'see line 4',
        },
      );
      launches(outcome);
      gate(1);

      final result = await run();

      expect(result, isNull);
      expect(
        failures.single.json[Ladder.disputeKey],
        'the test is wrong\n\nsee line 4',
      );
      expect(u.store.value.lastAgent, outcome);
    },
  );

  test(
    'a haltIf halt after the gate is thrown with no further attempt (A12)',
    () async {
      launches(const AgentOutcome(sessionId: 's', subtype: 'success'));
      gate(1, {'summary': 'case failed'});
      final halt = Halt(_key, 'characterize case failed');

      await expectLater(
        run(haltIf: (g) => g.summary == 'case failed' ? halt : null),
        throwsA(same(halt)),
      );
      verify(
        () => agents.runAgent(
          any(),
          key: any(named: 'key'),
          rung: any(named: 'rung'),
          attempt: any(named: 'attempt'),
        ),
      ).called(1);
      expect(failures, isEmpty);
    },
  );

  test(
    'a haltIf halt is thrown even when the agent reported done (A12)',
    () async {
      launches(
        const AgentOutcome(
          sessionId: 's',
          structured: {'status': 'done', 'summary': 'all good'},
        ),
      );
      gate(1);
      final halt = Halt(_key, 'characterize case failed');

      await expectLater(run(haltIf: (_) => halt), throwsA(same(halt)));
      expect(failures, isEmpty);
    },
  );
}

AgentSpec _spec() => AgentSpec(
  role: 'implementer',
  model: 'sonnet',
  effort: 'high',
  maxTurns: 30,
  sessionId: 's',
  prompt: 'p',
  systemPrompt: '',
  settingsFile: '',
);
