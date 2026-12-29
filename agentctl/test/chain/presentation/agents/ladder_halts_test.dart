import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/attempt_target.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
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
    gate: <String>['green'],
    phase: 'green',
    step: '01-01',
    brief: brief ?? (int r, List<GateOutcome> f, String? n) => 'BRIEF',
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

  List<Object?> capturedAttempt() {
    final List<Object?> pairs = verify(
      () => attempts.attempt(
        captureAny(),
        captureAny(),
        arbitrated: any(named: 'arbitrated'),
        haltIf: any(named: 'haltIf'),
      ),
    ).captured;
    final List<Object?> out = <Object?>[];
    for (int i = 0; i < pairs.length; i += 2) {
      final AttemptTarget target = pairs[i + 1]! as AttemptTarget;
      if (target.key == '01-01/green' && target.attempt == 3) {
        out
          ..add(pairs[i])
          ..add(target.rung);
      }
    }
    return out;
  }

  test('differing failures: two attempts per rung up to 5, diagnose once, notes to rung 5 (A12)', () async {
    script();
    final List<(int, String?)> notes = <(int, String?)>[];
    await expectLater(
      climb(
        brief: (int r, List<GateOutcome> f, String? n) {
          notes.add((r, n));
          return 'BRIEF';
        },
      ),
      exhausted(5),
    );
    expect(rungs, <int>[1, 1, 2, 2, 3, 3, 4, 4, 5, 5]);
    verify(() => arbiter.diagnose('01-01/green', any())).called(1);
    expect(notes, <(int, String?)>[
      for (final int r in <int>[1, 2, 3, 4]) ...<(int, String?)>[
        (r, null),
        (r, null),
      ],
      (5, 'DIAG'),
      (5, 'DIAG'),
    ]);
  });

  test('a role with max 2 diagnoses before rung 2, runs rungs 1, 1, 2, 2 and exhausts at rung 2 (A12)', () async {
    h.u = u = RunUnit(
      ladder: const LadderConfig(
        roles: <String, RoleRungs>{'implementer': RoleRungs(max: 2)},
      ),
    );
    script();
    final List<(int, String?)> notes = <(int, String?)>[];
    await expectLater(
      climb(
        brief: (int r, List<GateOutcome> f, String? n) {
          notes.add((r, n));
          return 'BRIEF';
        },
      ),
      exhausted(2),
    );
    expect(rungs, <int>[1, 1, 2, 2]);
    verify(() => arbiter.diagnose('01-01/green', any())).called(1);
    expect(notes, <(int, String?)>[
      (1, null),
      (1, null),
      (2, 'DIAG'),
      (2, 'DIAG'),
    ]);
  });

  test('a role with start 3 and max 3 runs two attempts on rung 3 and never '
      'diagnoses (A12)', () async {
    h.u = u = RunUnit(
      ladder: const LadderConfig(
        roles: <String, RoleRungs>{'implementer': RoleRungs(start: 3, max: 3)},
      ),
    );
    script();
    await expectLater(climb(), exhausted(3));
    expect(rungs, <int>[3, 3]);
    verifyNever(() => arbiter.diagnose(any(), any()));
  });

  test('a warm record resumes its session with the interrupted prompt before any fresh attempt (A12)', () async {
    saveRecord(const Duration(minutes: 2));
    script(passes: true);
    final LadderResult result = await climb();
    expect(result, const LadderResult(rung: 2));
    final List<Object?> captured = capturedAttempt();
    final AgentSpec resumed = captured[0]! as AgentSpec;
    expect(resumed.resume, isTrue);
    expect(resumed.sessionId, 'old-session');
    expect(
      resumed.prompt,
      'You were interrupted. Continue your task exactly where you left off.',
    );
    expect((captured[1]! as Rung).number, 2);
    expect(rungs, <int>[2]);
    verifyNever(() => agents.freshSession(any(), any()));
  });

  test('a cold record starts a fresh session at its rung, its brief carrying the work so far (A12)', () async {
    saveRecord(const Duration(minutes: 20));
    when(() => agents.freshSession(any(), any()))
        .thenAnswer((Invocation i) => ladderSpec('new-session', 'FRESH'));
    script(passes: true);
    final LadderResult result = await climb();
    expect(result, const LadderResult(rung: 2));
    verify(
      () => agents.freshSession(
        any(
          that: isA<AgentSpec>().having(
            (AgentSpec s) => s.prompt,
            'prompt',
            startsWith('BRIEF\n\nWORK'),
          ),
        ),
        'when the previous run ended',
      ),
    ).called(1);
    final List<Object?> captured = capturedAttempt();
    final AgentSpec fresh = captured[0]! as AgentSpec;
    expect(fresh.sessionId, 'new-session');
    expect(fresh.resume, isFalse);
    expect((captured[1]! as Rung).number, 2);
    expect(rungs, <int>[2]);
  });
}
