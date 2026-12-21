import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kFooter =
    '\n\n---\nWhen you are done, return your structured result.';

void main() {
  late RunUnit u;
  late MockLadderAttempt attempts;
  late MockArbiter arbiter;
  late MockAgentLauncher agents;
  late List<int> rungs;
  late List<AgentSpec> specs;

  setUpAll(() {
    registerFallbackValue(roles['implementer']);
    registerFallbackValue(const Rung(1, 'sonnet', 'low'));
    registerFallbackValue(GateOutcome(1, <String, Object?>{}, ''));
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(
      const AgentSpec(
        role: 'r',
        model: 'm',
        effort: 'e',
        maxTurns: 1,
        sessionId: 's',
        prompt: 'p',
        systemPrompt: 'sp',
        settingsFile: 'f',
      ),
    );
  });

  void stubCollaborators() {
    attempts = MockLadderAttempt();
    arbiter = MockArbiter();
    agents = MockAgentLauncher();
    when(() => agents.clock).thenReturn(u.clock);
    when(
      () => agents.spec(any(), any(), any(), any(), any(), any(), any(), any()),
    ).thenAnswer((Invocation i) {
      final List<dynamic> a = i.positionalArguments;
      return AgentSpec(
        role: (a[0] as Role).name,
        model: (a[1] as Rung).model,
        effort: (a[1] as Rung).effort,
        maxTurns: 30,
        sessionId: a[5] as String,
        prompt: a[7] as String,
        systemPrompt: '',
        settingsFile: '',
      );
    });
    when(() => arbiter.workSoFar(any())).thenAnswer((_) async => 'WORK');
    when(() => arbiter.diagnose(any(), any())).thenAnswer((_) async => 'DIAG');
  }

  Ladder build(RunUnit unit) {
    return Ladder(
      ctx: unit.ctx,
      store: unit.store,
      ws: unit.ws,
      paths: unit.paths,
      ledger: unit.ledger,
      attempts: attempts,
      arbiter: arbiter,
      budgetGuard: MockBudgetGuard(),
      agents: agents,
      gateRunner: MockGateRunner(),
    );
  }

  void script(Map<String, Object?>? Function(int call) outcomes) {
    int call = 0;
    when(
      () => attempts.attempt(
        any(),
        key: any(named: 'key'),
        rung: any(named: 'rung'),
        attempt: any(named: 'attempt'),
        gate: any(named: 'gate'),
        step: any(named: 'step'),
        failures: any(named: 'failures'),
        arbitrated: any(named: 'arbitrated'),
        haltIf: any(named: 'haltIf'),
      ),
    ).thenAnswer((Invocation i) async {
      final Rung rung = i.namedArguments[#rung] as Rung;
      final List<GateOutcome> failures =
          i.namedArguments[#failures] as List<GateOutcome>;
      rungs.add(rung.number);
      specs.add(i.positionalArguments.first as AgentSpec);
      final Map<String, Object?>? json = outcomes(call++);
      if (json == null) {
        return LadderResult(rung: rung.number);
      }
      failures.add(GateOutcome(1, <String, Object?>{...json}, ''));
      return null;
    });
  }

  Future<LadderResult> climb(
    Ladder ladder, {
    String Function(int, List<GateOutcome>, String?)? brief,
  }) => ladder.climb(
    key: '01-01/green',
    role: roles['implementer']!,
    gate: <String>['green'],
    phase: 'green',
    step: '01-01',
    brief: brief ?? (int r, List<GateOutcome> f, String? n) => 'BRIEF',
  );

  List<Map<String, Object?>> noProgress() => <Map<String, Object?>>[
    for (final Map<String, Object?> r in u.ledger.read())
      if (r['kind'] == 'no_progress') r,
  ];

  Map<String, Object?> differing(int n) => <String, Object?>{
    'summary': 'x',
    'failure_no': n,
  };
  const Map<String, String> same = <String, String>{'summary': 'x'};

  setUp(() {
    u = RunUnit();
    rungs = <int>[];
    specs = <AgentSpec>[];
    stubCollaborators();
  });

  test('differing failures climb rungs 1, 1, 2, 2, 3 and the fifth attempt wins (A12)', () async {
    script((int n) => n == 4 ? null : differing(n));
    final LadderResult result = await climb(build(u));
    expect(rungs, <int>[1, 1, 2, 2, 3]);
    expect(result, const LadderResult(rung: 3));
    expect(noProgress(), isEmpty);
  });

  test(
    'each attempt gets a fresh session whose prompt is its brief and footer, '
    'naming no rung (A12)',
    () async {
      script((int n) => n == 1 ? null : differing(n));
      final List<(int, int, String?)> briefed = <(int, int, String?)>[];
      final LadderResult result = await climb(
        build(u),
        brief: (int r, List<GateOutcome> f, String? n) {
          briefed.add((r, f.length, n));
          return 'BRIEF after ${f.length} failures';
        },
      );
      expect(result, const LadderResult(rung: 1));
      expect(briefed, <(int, int, void)>[(1, 0, null), (1, 1, null)]);
      expect(specs.map((AgentSpec s) => s.sessionId).toSet(), hasLength(2));
      const String first = 'BRIEF after 0 failures';
      const String second = 'BRIEF after 1 failures\n\nWORK';
      expect(specs[0].prompt, '$first$_kFooter');
      expect(specs[1].prompt, '$second$_kFooter');
      expect(
        specs.map((AgentSpec s) => s.prompt),
        everyElement(isNot(contains('rung'))),
      );
      expect(
        u.files.read(u.paths.brief(specs[0].sessionId)).toNullable(),
        first,
      );
      expect(
        u.files.read(u.paths.brief(specs[1].sessionId)).toNullable(),
        second,
      );
      verify(() => arbiter.workSoFar('01-01/green')).called(1);
    },
  );

  test('with ladder roles {test-writer: start 2} the first attempt runs on '
      'rung 2 (A12)', () async {
    u = RunUnit(
      ladder: const LadderConfig(
        roles: <String, RoleRungs>{'test-writer': RoleRungs(start: 2)},
      ),
    );
    script((_) => null);
    final LadderResult result = await build(u).climb(
      key: '01-01/red',
      role: roles['test-writer']!,
      gate: <String>['red'],
      phase: 'red',
      step: '01-01',
      brief: (int r, List<GateOutcome> f, String? n) => 'BRIEF',
    );
    expect(rungs, <int>[2]);
    expect(result, const LadderResult(rung: 2));
  });

  test("identical failures skip to another model's rung, then a third halts "
      'as stuck (A12)', () async {
    script((_) => same);
    await expectLater(
      climb(build(u)),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.reason, 'reason', startsWith('stuck:'))
            .having((Halt h) => h.reason, 'reason', contains('3 times'))
            .having((Halt h) => h.deferrable, 'deferrable', isTrue),
      ),
    );
    expect(rungs, <int>[1, 1, 4]);
    expect(
      <(Object?, Object?)>[
        for (final Map<String, Object?> r in noProgress())
          (r['action'], r['rung']),
      ],
      <(String, int)>[('skip', 1), ('halt', 4)],
    );
    expect(
      noProgress().map((Map<String, Object?> r) => r['fingerprint']).toSet(),
      hasLength(1),
    );
  });

  test(
    'one-model ladder: second identical failure halts as stuck (A12)',
    () async {
      u = RunUnit(
        ladder: const LadderConfig(
          rungs: <Rung>[Rung(1, 'sonnet', 'low'), Rung(2, 'sonnet', 'high')],
        ),
      );
      script((_) => same);
      await expectLater(
        climb(build(u)),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            startsWith('stuck:'),
          ),
        ),
      );
      expect(rungs, <int>[1, 1]);
      expect(noProgress().single['action'], 'halt');
    },
  );

  test('agent_dispute moves the next attempt up a rung; a second dispute in a '
      'row halts deferrable (A12)', () async {
    script(
      (int n) => <String, Object?>{
        ...differing(n),
        Ladder.disputeKey: 'the gate misreads it',
      },
    );
    await expectLater(
      climb(build(u)),
      throwsA(
        isA<Halt>()
            .having(
              (Halt h) => h.reason,
              'reason',
              'two agents in a row dispute the gate',
            )
            .having((Halt h) => h.deferrable, 'deferrable', isTrue)
            .having(
              (Halt h) => h.details,
              'details',
              contains('the gate misreads it'),
            ),
      ),
    );
    expect(rungs, <int>[1, 2]);
    verifyNever(() => arbiter.diagnose(any(), any()));
  });

  Future<LadderResult> climbSettling(
    Future<LadderResult?> Function(GateOutcome last) settle,
  ) => build(u).climb(
    key: '01-01/polish',
    role: roles['implementer']!,
    gate: <String>['polish'],
    phase: 'polish',
    step: '01-01',
    brief: (int r, List<GateOutcome> f, String? n) => 'BRIEF',
    settleDispute: settle,
  );

  Map<String, Object?> disputing(int n) => <String, Object?>{
    ...differing(n),
    Ladder.disputeKey: 'the gate misreads it',
  };

  test('a second dispute in a row asks settleDispute with the last failure, '
      'a result ends the climb (A3)', () async {
    script(disputing);
    final List<GateOutcome> asked = <GateOutcome>[];

    final LadderResult r = await climbSettling((GateOutcome last) async {
      asked.add(last);
      return const LadderResult(rung: 2);
    });

    expect(r.rung, 2);
    expect(asked, hasLength(1));
    expect(asked.single.json[Ladder.disputeKey], 'the gate misreads it');
    expect(rungs, <int>[1, 2]);
  });

  test('settleDispute returning null halts as before (A3)', () async {
    script(disputing);

    await expectLater(
      climbSettling((GateOutcome last) async => null),
      throwsA(
        isA<Halt>().having(
          (Halt h) => h.reason,
          'reason',
          'two agents in a row dispute the gate',
        ),
      ),
    );
  });

  test('settleDispute is not asked after a single dispute (A3)', () async {
    script(
      (int n) => n == 0
          ? disputing(n)
          : n == 1
          ? differing(n)
          : null,
    );
    int asked = 0;

    await climbSettling((GateOutcome last) async {
      asked++;
      return const LadderResult(rung: 9);
    });

    expect(asked, 0);
  });
}
