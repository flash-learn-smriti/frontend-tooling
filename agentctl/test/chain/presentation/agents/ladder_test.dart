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

const _footer = '\n\n---\nWhen you are done, return your structured result.';

void main() {
  late RunUnit u;
  late MockLadderAttempt attempts;
  late MockArbiter arbiter;
  late MockAgentLauncher agents;
  late List<int> rungs;
  late List<AgentSpec> specs;

  setUpAll(() {
    registerFallbackValue(roles['implementer']!);
    registerFallbackValue(const Rung(1, 'sonnet', 'low'));
    registerFallbackValue(GateOutcome(1, {}, ''));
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
    ).thenAnswer((i) {
      final a = i.positionalArguments;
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

  /// Stubs `attempt`: [outcomes] gives each call's failure json, or null when
  /// that attempt passes.
  void script(Map<String, Object?>? Function(int call) outcomes) {
    var call = 0;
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
    ).thenAnswer((i) async {
      final rung = i.namedArguments[#rung] as Rung;
      final failures = i.namedArguments[#failures] as List<GateOutcome>;
      rungs.add(rung.number);
      specs.add(i.positionalArguments.first as AgentSpec);
      final json = outcomes(call++);
      if (json == null) return LadderResult(rung: rung.number);
      failures.add(GateOutcome(1, {...json}, ''));
      return null;
    });
  }

  Future<LadderResult> climb(
    Ladder ladder, {
    String Function(int, List<GateOutcome>, String?)? brief,
  }) => ladder.climb(
    key: '01-01/green',
    role: roles['implementer']!,
    gate: ['green'],
    phase: 'green',
    step: '01-01',
    brief: brief ?? (r, f, n) => 'BRIEF',
  );

  List<Map<String, Object?>> noProgress() => [
    for (final r in u.ledger.read())
      if (r['kind'] == 'no_progress') r,
  ];

  Map<String, Object?> differing(int n) => {'summary': 'x', 'failure_no': n};
  const same = {'summary': 'x'};

  setUp(() {
    u = RunUnit();
    rungs = [];
    specs = [];
    stubCollaborators();
  });

  test(
    'differing failures run attempts on rungs 1, 1, 2, 2, 3 and the pass of '
    "the fifth attempt is climb's result, with no no_progress row (A12)",
    () async {
      script((n) => n == 4 ? null : differing(n));
      final result = await climb(build(u));
      expect(rungs, [1, 1, 2, 2, 3]);
      expect(result, const LadderResult(rung: 3));
      expect(noProgress(), isEmpty);
    },
  );

  test(
    'each attempt gets a new session whose brief is brief(rung, failures, '
    'notes), plus the work so far once a failure exists, and whose prompt is '
    'that text and the structured-result footer, naming no rung (A12)',
    () async {
      script((n) => n == 1 ? null : differing(n));
      final briefed = <(int, int, String?)>[];
      final result = await climb(
        build(u),
        brief: (r, f, n) {
          briefed.add((r, f.length, n));
          return 'BRIEF after ${f.length} failures';
        },
      );
      expect(result, const LadderResult(rung: 1));
      expect(briefed, [(1, 0, null), (1, 1, null)]);
      expect(specs.map((s) => s.sessionId).toSet(), hasLength(2));
      const first = 'BRIEF after 0 failures';
      const second = 'BRIEF after 1 failures\n\nWORK';
      expect(specs[0].prompt, '$first$_footer');
      expect(specs[1].prompt, '$second$_footer');
      expect(specs.map((s) => s.prompt), everyElement(isNot(contains('rung'))));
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
      ladder: const LadderConfig(roles: {'test-writer': RoleRungs(start: 2)}),
    );
    script((_) => null);
    final result = await build(u).climb(
      key: '01-01/red',
      role: roles['test-writer']!,
      gate: ['red'],
      phase: 'red',
      step: '01-01',
      brief: (r, f, n) => 'BRIEF',
    );
    expect(rungs, [2]);
    expect(result, const LadderResult(rung: 2));
  });

  test('two identical failures at rung 1 record a no_progress skip and run the '
      'next attempt on the first rung of another model; a third identical '
      'failure halts as stuck (A12)', () async {
    script((_) => same);
    await expectLater(
      climb(build(u)),
      throwsA(
        isA<Halt>()
            .having((h) => h.reason, 'reason', startsWith('stuck:'))
            .having((h) => h.reason, 'reason', contains('3 times'))
            .having((h) => h.deferrable, 'deferrable', isTrue),
      ),
    );
    expect(rungs, [1, 1, 4]);
    expect(
      [for (final r in noProgress()) (r['action'], r['rung'])],
      [('skip', 1), ('halt', 4)],
    );
    expect(noProgress().map((r) => r['fingerprint']).toSet(), hasLength(1));
  });

  test('when every rung is one model the second identical failure halts as '
      'stuck with one no_progress halt row (A12)', () async {
    u = RunUnit(
      ladder: const LadderConfig(
        rungs: [Rung(1, 'sonnet', 'low'), Rung(2, 'sonnet', 'high')],
      ),
    );
    script((_) => same);
    await expectLater(
      climb(build(u)),
      throwsA(
        isA<Halt>().having((h) => h.reason, 'reason', startsWith('stuck:')),
      ),
    );
    expect(rungs, [1, 1]);
    expect(noProgress().single['action'], 'halt');
  });

  test('a failure carrying agent_dispute moves the next attempt up a rung; a '
      "second dispute in a row halts 'two agents in a row dispute the gate', "
      'deferrable, without a diagnosis (A12)', () async {
    script((n) => {...differing(n), Ladder.disputeKey: 'the gate misreads it'});
    await expectLater(
      climb(build(u)),
      throwsA(
        isA<Halt>()
            .having(
              (h) => h.reason,
              'reason',
              'two agents in a row dispute the gate',
            )
            .having((h) => h.deferrable, 'deferrable', isTrue)
            .having(
              (h) => h.details,
              'details',
              contains('the gate misreads it'),
            ),
      ),
    );
    expect(rungs, [1, 2]);
    verifyNever(() => arbiter.diagnose(any(), any()));
  });
}
