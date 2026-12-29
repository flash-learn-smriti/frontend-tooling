import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/attempt_target.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder_attempt.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kKey = '01-01/green';

void main() {
  late RunUnit u;
  late MockAgentLauncher agents;
  late MockGateRunner gateRunner;
  late MockBudgetGuard guard;
  late List<GateOutcome> failures;
  late List<AgentRow> rows;

  setUpAll(() {
    registerFallbackValue(_spec());
    registerFallbackValue(GateOutcome(1, <String, Object?>{}, ''));
  });

  setUp(() {
    u = RunUnit();
    agents = MockAgentLauncher();
    gateRunner = MockGateRunner();
    guard = MockBudgetGuard();
    failures = <GateOutcome>[];
    rows = <AgentRow>[];
    when(() => guard.runs(any())).thenAnswer((_) => rows);
    when(() => guard.tooBig(any(), any(), any(), any()))
        .thenReturn(Halt(_kKey, 'step too big: stub'));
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

  void gate(
    int exit, [
    Map<String, Object?> json = const <String, Object?>{'summary': 'red'},
  ]) {
    when(() => gateRunner.runGate(any(), key: any(named: 'key'))).thenAnswer(
      (_) async => GateOutcome(exit, Map<String, Object?>.of(json), ''),
    );
  }

  Future<LadderResult?> run({Halt? Function(GateOutcome g)? haltIf}) =>
      sut().attempt(
        _spec(),
        AttemptTarget(
          key: _kKey,
          rung: const Rung(2, 'sonnet', 'high'),
          attempt: 1,
          gate: const <String>['gate'],
          step: '01-01',
          failures: failures,
        ),
        haltIf: haltIf,
      );

  AgentRow row(String subtype) => AgentRow(
    launch: 'l',
    key: _kKey,
    role: 'implementer',
    rung: 1,
    attempt: 1,
    model: 'sonnet',
    effort: 'high',
    session: 's',
    subtype: subtype,
  );

  test('a passing gate records a pass row with key, rung and last failure summary, '
      'and returns it (A12)', () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'success'));
    gate(0);
    failures.add(
      GateOutcome(1, <String, Object?>{'summary': 'earlier red'}, ''),
    );

    final LadderResult? result = await run();

    expect(result, const LadderResult(rung: 2));
    final PassRow pass = u.ledger.rows().single as PassRow;
    expect(pass.key, _kKey);
    expect(pass.rung, 2);
    expect(pass.lastFailure, 'earlier red');
  });

  test('budget_exceeded under limit adds agent_budget, no halt; interrupts are not overruns (A12)', () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'budget_exceeded'));
    gate(1);
    rows
      ..add(row('budget_exceeded'))
      ..add(row('interrupted'));

    final LadderResult? result = await run();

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
        isA<Halt>().having(
          (Halt h) => h.reason,
          'reason',
          'step too big: stub',
        ),
      ),
    );
    verify(
      () => guard.tooBig(
        _kKey,
        '01-01',
        '2 runs went over the 500000-token run limit',
        any(),
      ),
    ).called(1);
    expect(failures, isEmpty);
  });

  test('a non-arbitrated test_dispute gate failure adds summary and notes under agent_dispute (A12)', () async {
    const AgentOutcome outcome = AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{
        'status': 'test_dispute',
        'summary': 'the test is wrong',
        'notes': 'see line 4',
      },
    );
    launches(outcome);
    gate(1);

    final LadderResult? result = await run();

    expect(result, isNull);
    expect(
      failures.single.json[Ladder.disputeKey],
      'the test is wrong\n\nsee line 4',
    );
    expect(u.store.value.lastAgent, outcome);
  });

  test(
    'a haltIf halt after the gate is thrown with no further attempt (A12)',
    () async {
      launches(const AgentOutcome(sessionId: 's', subtype: 'success'));
      gate(1, <String, Object?>{'summary': 'case failed'});
      final Halt halt = Halt(_kKey, 'characterize case failed');

      await expectLater(
        run(
          haltIf: (GateOutcome g) => g.summary == 'case failed' ? halt : null,
        ),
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
          structured: <String, Object?>{
            'status': 'done',
            'summary': 'all good',
          },
        ),
      );
      gate(1);
      final Halt halt = Halt(_kKey, 'characterize case failed');

      await expectLater(run(haltIf: (_) => halt), throwsA(same(halt)));
      expect(failures, isEmpty);
    },
  );
  Future<LadderResult?> runArbitrated() => sut().attempt(
    _spec(),
    AttemptTarget(
      key: _kKey,
      rung: const Rung(2, 'sonnet', 'high'),
      attempt: 1,
      gate: const <String>['gate'],
      step: '01-01',
      failures: failures,
    ),
    arbitrated: true,
  );

  test(
    'an arbitrated dispute returns the last failure as its lastFailure (A33)',
    () async {
      launches(
        const AgentOutcome(
          sessionId: 's',
          structured: <String, Object?>{'status': 'test_dispute'},
        ),
      );
      failures.add(GateOutcome(1, <String, Object?>{'summary': 'earlier'}, ''));

      final LadderResult? result = await runArbitrated();

      expect(result?.dispute, isNotNull);
      expect(result?.lastFailure, same(failures.last));
      verifyNever(() => gateRunner.runGate(any(), key: any(named: 'key')));
    },
  );

  test('an arbitrated dispute with no earlier failure has a null lastFailure (A33)', () async {
    launches(
      const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{'status': 'test_dispute'},
      ),
    );

    final LadderResult? result = await runArbitrated();

    expect(result?.dispute, isNotNull);
    expect(result?.lastFailure, isNull);
  });

  test('a test-side gate failure returns a testFailure result without adding a failure (#905)', () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'success'));
    gate(1, <String, Object?>{
      'summary': 'red',
      'failing_errors': <String>['MissingStubError: lookup'],
    });

    final LadderResult? result = await run();

    expect(result?.passed, isFalse);
    expect(result?.rung, 2);
    expect(result?.testFailure?.failingErrors, <String>[
      'MissingStubError: lookup',
    ]);
    expect(failures, isEmpty);
    verify(
      () => agents.runAgent(
        any(),
        key: any(named: 'key'),
        rung: any(named: 'rung'),
        attempt: any(named: 'attempt'),
      ),
    ).called(1);
  });

  test('a test-side failure on an overrun run returns the testFailure, not tooBig (#905)', () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'budget_exceeded'));
    gate(1, <String, Object?>{
      'summary': 'red',
      'failing_errors': <String>['MissingStubError: lookup'],
    });
    rows
      ..add(row('budget_exceeded'))
      ..add(row('budget_exceeded'));

    final LadderResult? result = await run();

    expect(result?.testFailure, isNotNull);
    verifyNever(() => guard.tooBig(any(), any(), any(), any()));
  });

  test('a blocked agent with notes records them as agent_blocked on the '
      'failure (A12)', () async {
    launches(
      const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{
          'status': 'blocked',
          'notes': 'the schema file is missing',
        },
      ),
    );
    gate(1);

    expect(await run(), isNull);
    expect(failures.single.json['agent_blocked'], 'the schema file is missing');
  });

  test('a blocked agent without notes records its text as agent_blocked '
      '(A12)', () async {
    launches(
      const AgentOutcome(
        sessionId: 's',
        text: 'stuck on the lookup',
        structured: <String, Object?>{'status': 'blocked'},
      ),
    );
    gate(1);

    expect(await run(), isNull);
    expect(failures.single.json['agent_blocked'], 'stuck on the lookup');
  });

  test('a test_dispute with only a summary records the summary alone as '
      'agent_dispute (A12)', () async {
    launches(
      const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{
          'status': 'test_dispute',
          'summary': 'the test is wrong',
        },
      ),
    );
    gate(1);

    expect(await run(), isNull);
    expect(failures.single.json[Ladder.disputeKey], 'the test is wrong');
  });

  test('a test_dispute with no summary or notes records an empty '
      'agent_dispute (A12)', () async {
    launches(
      const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{'status': 'test_dispute'},
      ),
    );
    gate(1);

    expect(await run(), isNull);
    expect(failures.single.json[Ladder.disputeKey], '');
  });

  test('a passing gate with no earlier failure records a pass with a null '
      'lastFailure (A12)', () async {
    launches(const AgentOutcome(sessionId: 's', subtype: 'success'));
    gate(0);

    final LadderResult? result = await run();

    expect(result, const LadderResult(rung: 2));
    final PassRow pass = u.ledger.rows().single as PassRow;
    expect(pass.lastFailure, isNull);
  });

  group('a gate that could not run (G5)', () {
    Future<Halt> halted(GateOutcome g) async {
      launches(const AgentOutcome(sessionId: 's', subtype: 'success'));
      when(() => gateRunner.runGate(any(), key: any(named: 'key')))
          .thenAnswer((_) async => g);
      try {
        await run();
      } on Halt catch (h) {
        return h;
      }
      fail('expected a Halt');
    }

    test('names the exit code and the tail of the output when the gate '
        'printed no summary', () async {
      final Halt h = await halted(
        GateOutcome(
          2,
          <String, Object?>{},
          <String>[for (int i = 1; i <= 12; i++) 'stderr line $i'].join('\n'),
        ),
      );

      expect(h.reason, startsWith('the gate could not run'));
      expect(h.reason, matches(RegExp('exit(?: code)? 2')));
      expect(h.reason, contains('stderr line 12'));
      expect(h.reason, contains('stderr line 9'));
    });

    test('still names the exit code when the gate printed nothing at '
        'all, instead of ending in an empty reason', () async {
      final Halt h = await halted(GateOutcome(127, <String, Object?>{}, ''));

      expect(h.reason, matches(RegExp('exit(?: code)? 127')));
      expect(h.reason.trimRight(), isNot(endsWith(':')));
    });
  });
}

AgentSpec _spec() => const AgentSpec(
  role: 'implementer',
  model: 'sonnet',
  effort: 'high',
  maxTurns: 30,
  sessionId: 's',
  prompt: 'p',
  systemPrompt: '',
  settingsFile: '',
);
