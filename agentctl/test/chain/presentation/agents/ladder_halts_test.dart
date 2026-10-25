import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/roles.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/ladder_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late LadderHarness h;
  late RunUnit u;
  late MockLadderAttempt attempts;
  late MockArbiter arbiter;
  late MockAgentLauncher agents;
  late List<int> rungs;

  setUpAll(LadderHarness.registerFallbacks);

  setUp(() {
    h = LadderHarness()..stubCollaborators();
    u = h.u;
    rungs = h.rungs;
    attempts = h.attempts;
    arbiter = h.arbiter;
    agents = h.agents;
  });

  void script({bool passes = false}) => h.script(passes: passes);

  Future<LadderResult> climb({
    String Function(int, List<GateOutcome>, String?)? brief,
  }) => h.build().climb(
    key: '01-01/green',
    role: roles['implementer']!,
    gate: ['green'],
    phase: 'green',
    step: '01-01',
    brief: brief ?? (r, f, n) => 'BRIEF',
  );

  Matcher exhausted(int rung) => ladderExhausted(rung, overridable: true);

  void saveRecord(Duration age) {
    InProgress(
      chain: '01',
      key: '01-01/green',
      role: 'implementer',
      rung: 2,
      attempt: 3,
      session: 'old-session',
      model: 'sonnet',
      effort: 'high',
      savedAt: u.clock.now().subtract(age),
    ).save(u.paths.inProgress, files: u.files);
    when(() => agents.warm(any())).thenReturn(age.inMinutes < 10);
  }

  List<Object?> capturedAttempt() => verify(
    () => attempts.attempt(
      captureAny(),
      key: '01-01/green',
      rung: captureAny(named: 'rung'),
      attempt: 3,
      gate: any(named: 'gate'),
      step: any(named: 'step'),
      failures: any(named: 'failures'),
      arbitrated: any(named: 'arbitrated'),
      haltIf: any(named: 'haltIf'),
    ),
  ).captured;

  test(
    'differing failures run two attempts on each of five rungs, diagnose once '
    "before rung 5 and pass its notes to rung 5's brief, then throw an "
    "exhausted, deferrable 'still fails after the last rung (rung 5)' (A12)",
    () async {
      script();
      final notes = <(int, String?)>[];
      await expectLater(
        climb(
          brief: (r, f, n) {
            notes.add((r, n));
            return 'BRIEF';
          },
        ),
        exhausted(5),
      );
      expect(rungs, [1, 1, 2, 2, 3, 3, 4, 4, 5, 5]);
      verify(() => arbiter.diagnose('01-01/green', any())).called(1);
      expect(notes, [
        for (final r in [1, 2, 3, 4]) ...[(r, null), (r, null)],
        (5, 'DIAG'),
        (5, 'DIAG'),
      ]);
    },
  );

  test('a role with max_rung 2 diagnoses before rung 2, runs rungs 1, 1, 2, 2 '
      'and throws exhausted naming rung 2 (A12)', () async {
    h.u = u = RunUnit(
      ladder: const LadderConfig(roles: {'implementer': RoleRungs(max: 2)}),
    );
    script();
    final notes = <(int, String?)>[];
    await expectLater(
      climb(
        brief: (r, f, n) {
          notes.add((r, n));
          return 'BRIEF';
        },
      ),
      exhausted(2),
    );
    expect(rungs, [1, 1, 2, 2]);
    verify(() => arbiter.diagnose('01-01/green', any())).called(1);
    expect(notes, [(1, null), (1, null), (2, 'DIAG'), (2, 'DIAG')]);
  });

  test('a role with start 3 and max 3 runs two attempts on rung 3 and never '
      'diagnoses (A12)', () async {
    h.u = u = RunUnit(
      ladder: const LadderConfig(
        roles: {'implementer': RoleRungs(start: 3, max: 3)},
      ),
    );
    script();
    await expectLater(climb(), exhausted(3));
    expect(rungs, [3, 3]);
    verifyNever(() => arbiter.diagnose(any(), any()));
  });

  test('a warm in-progress record of the key and role resumes its session '
      "with the interrupted prompt at the record's rung and attempt before "
      'any fresh attempt (A12)', () async {
    saveRecord(const Duration(minutes: 2));
    script(passes: true);
    final result = await climb();
    expect(result, const LadderResult(rung: 2));
    final captured = capturedAttempt();
    final resumed = captured[0] as AgentSpec;
    expect(resumed.resume, isTrue);
    expect(resumed.sessionId, 'old-session');
    expect(
      resumed.prompt,
      'You were interrupted. Continue your task exactly where you left off.',
    );
    expect((captured[1] as Rung).number, 2);
    expect(rungs, [2]);
    verifyNever(() => agents.freshSession(any(), any()));
  });

  test("a cold record starts a fresh session at the record's rung and "
      'attempt, its brief carrying the work so far (A12)', () async {
    saveRecord(const Duration(minutes: 20));
    when(() => agents.freshSession(any(), any()))
        .thenAnswer((i) => ladderSpec('new-session', 'FRESH'));
    script(passes: true);
    final result = await climb();
    expect(result, const LadderResult(rung: 2));
    verify(
      () => agents.freshSession(
        any(
          that: isA<AgentSpec>().having(
            (s) => s.prompt,
            'prompt',
            startsWith('BRIEF\n\nWORK'),
          ),
        ),
        'when the previous run ended',
      ),
    ).called(1);
    final captured = capturedAttempt();
    final fresh = captured[0] as AgentSpec;
    expect(fresh.sessionId, 'new-session');
    expect(fresh.resume, isFalse);
    expect((captured[1] as Rung).number, 2);
    expect(rungs, [2]);
  });
}
