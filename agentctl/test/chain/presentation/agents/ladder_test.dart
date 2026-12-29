import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/attempt_target.dart';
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
  late MockGateRunner gates;

  setUpAll(() {
    registerFallbackValue(roles['implementer']);
    registerFallbackValue(const Rung(1, 'sonnet', 'low'));
    registerFallbackValue(
      const AttemptTarget(
        key: 'k',
        rung: Rung(1, 'sonnet', 'low'),
        attempt: 1,
        gate: <String>[],
        step: 's',
        failures: <GateOutcome>[],
      ),
    );
    registerFallbackValue(GateOutcome(1, <String, Object?>{}, ''));
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(
      const InProgress(
        chain: '01',
        key: 'k',
        role: 'r',
        rung: 1,
        attempt: 1,
        session: 's',
        model: 'm',
        effort: 'e',
      ),
    );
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
    gates = MockGateRunner();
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
      gateRunner: gates,
    );
  }

  void script(Map<String, Object?>? Function(int call) outcomes) {
    int call = 0;
    when(
      () => attempts.attempt(
        any(),
        any(),
        arbitrated: any(named: 'arbitrated'),
        haltIf: any(named: 'haltIf'),
      ),
    ).thenAnswer((Invocation i) async {
      final Rung rung = (i.positionalArguments[1] as AttemptTarget).rung;
      final List<GateOutcome> failures =
          (i.positionalArguments[1] as AttemptTarget).failures;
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

  test(
    'a second dispute after prior failures asks settleDispute with the '
    'last failure, and the next rung brief sees every failure (A3)',
    () async {
      script(disputing);
      final List<GateOutcome> prior = <GateOutcome>[
        GateOutcome(1, <String, Object?>{
          'summary': 'old',
          'failure_no': 'p',
        }, ''),
      ];
      final List<GateOutcome> asked = <GateOutcome>[];
      final List<String> briefed = <String>[];

      final LadderResult result = await build(u).climb(
        key: '01-01/green',
        role: roles['implementer']!,
        gate: <String>['green'],
        phase: 'green',
        step: '01-01',
        brief: (int r, List<GateOutcome> f, String? n) {
          briefed.add('BRIEF rung $r with ${f.length} failures');
          return briefed.last;
        },
        prior: prior,
        settleDispute: (GateOutcome last) async {
          asked.add(last);
          return const LadderResult(rung: 7);
        },
      );

      expect(result, const LadderResult(rung: 7));
      expect(rungs, <int>[1, 2]);
      expect(briefed, <String>[
        'BRIEF rung 1 with 1 failures',
        'BRIEF rung 2 with 2 failures',
      ]);
      expect(
        specs[1].prompt,
        startsWith('BRIEF rung 2 with 2 failures\n\nWORK'),
      );
      expect(asked, hasLength(1));
      expect(asked.single.json[Ladder.disputeKey], 'the gate misreads it');
      expect(u.ledger.rows(), isEmpty);
      expect(prior.single.json['summary'], 'old');
    },
  );

  test('a warm record whose resumed attempt fails climbs from the record rung '
      'plus one (A12)', () async {
    InProgress(
      chain: '01',
      key: '01-01/green',
      role: 'implementer',
      rung: 2,
      attempt: 1,
      session: 'old-session',
      model: 'sonnet',
      effort: 'high',
      savedAt: u.clock.now(),
    ).save(u.paths.inProgress, files: u.files);
    when(() => agents.warm(any())).thenReturn(true);
    script((int n) => n == 0 ? differing(n) : null);

    final LadderResult result = await climb(build(u));

    expect(rungs, <int>[2, 3]);
    expect(result, const LadderResult(rung: 3));
    expect(noProgress(), isEmpty);
  });

  test('a repeated failure on the last rung with no other model halts as stuck '
      'at once (A12)', () async {
    script((_) => same);

    await expectLater(
      build(u).climb(
        key: '01-01/green',
        role: roles['implementer']!,
        gate: <String>['green'],
        phase: 'green',
        step: '01-01',
        brief: (int r, List<GateOutcome> f, String? n) => 'BRIEF',
        maxRung: 1,
        diagnoseLast: false,
      ),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.reason, 'reason', startsWith('stuck:'))
            .having((Halt h) => h.reason, 'reason', contains('2 times')),
      ),
    );
    expect(rungs, <int>[1, 1]);
    expect(
      <(Object?, Object?)>[
        for (final Map<String, Object?> r in noProgress())
          (r['action'], r['rung']),
      ],
      <(String, int)>[('halt', 1)],
    );
  });

  group('climb from an explicit start and gate-first runs', () {
    Future<LadderResult> climbWith({
      int? startRung,
      bool gateFirst = false,
      Halt? Function(GateOutcome g)? haltIf,
      String Function(int, List<GateOutcome>, String?)? brief,
    }) => build(u).climb(
      key: '01-01/green',
      role: roles['implementer']!,
      gate: <String>['green'],
      phase: 'green',
      step: '01-01',
      brief: brief ?? (int r, List<GateOutcome> f, String? n) => 'BRIEF',
      startRung: startRung,
      gateFirst: gateFirst,
      haltIf: haltIf,
    );

    void gateReturns(GateOutcome g) {
      when(() => gates.runGate(any(), key: any(named: 'key')))
          .thenAnswer((_) async => g);
    }

    test('an explicit startRung overrides the configured start and climbs '
        'from that rung (A12)', () async {
      script((int n) => n == 2 ? null : differing(n));

      final LadderResult result = await climbWith(startRung: 2);

      expect(rungs, <int>[2, 2, 3]);
      expect(result, const LadderResult(rung: 3));
    });

    test('with gateFirst a failing gate carrying failing errors returns a '
        'test-side failure at rung 0 and launches nothing (#905)', () async {
      final GateOutcome g = GateOutcome(1, <String, Object?>{
        'summary': 'red',
        'failing_errors': <String>['MissingStubError: lookup'],
      }, '');
      gateReturns(g);
      script((_) => null);

      final LadderResult result = await climbWith(gateFirst: true);

      expect(result.rung, 0);
      expect(identical(result.testFailure, g), isTrue);
      expect(rungs, isEmpty);
    });

    test('with gateFirst a halt from haltIf on the gate is thrown before any '
        'agent launches (A12)', () async {
      gateReturns(GateOutcome(1, <String, Object?>{'summary': 'red'}, ''));
      script((_) => null);
      final Halt halt = Halt('01-01/green', 'characterize case failed');

      await expectLater(
        climbWith(gateFirst: true, haltIf: (GateOutcome g) => halt),
        throwsA(
          isA<Halt>().having(
            (Halt h) => identical(h, halt),
            'same halt',
            isTrue,
          ),
        ),
      );
      expect(rungs, isEmpty);
    });

    test('with gateFirst a plain failing gate is the first failure the '
        'brief sees (A12)', () async {
      gateReturns(GateOutcome(1, <String, Object?>{'summary': 'red'}, ''));
      script((_) => null);
      final List<int> seen = <int>[];

      final LadderResult result = await climbWith(
        gateFirst: true,
        brief: (int r, List<GateOutcome> f, String? n) {
          seen.add(f.length);
          return 'BRIEF';
        },
      );

      expect(seen, <int>[1]);
      expect(rungs, <int>[1]);
      expect(result, const LadderResult(rung: 1));
    });
  });
}
