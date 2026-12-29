import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/attempt_target.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import 'mocks.dart';
import 'run_unit.dart';

AgentSpec ladderSpec(String session, String prompt) => AgentSpec(
  role: 'implementer',
  model: 'sonnet',
  effort: 'high',
  maxTurns: 30,
  sessionId: session,
  prompt: prompt,
  systemPrompt: '',
  settingsFile: '',
);

class LadderHarness {
  LadderHarness() : u = RunUnit();

  RunUnit u;
  final MockLadderAttempt attempts = MockLadderAttempt();
  final MockArbiter arbiter = MockArbiter();
  final MockAgentLauncher agents = MockAgentLauncher();
  final MockGateRunner gateRunner = MockGateRunner();

  final List<int> rungs = <int>[];

  static void registerFallbacks() {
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
    registerFallbackValue(ladderSpec('fallback', 'p'));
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
  }

  void stubCollaborators() {
    when(
      () => agents.spec(any(), any(), any(), any(), any(), any(), any(), any()),
    ).thenAnswer((Invocation i) {
      final List<dynamic> a = i.positionalArguments;
      return ladderSpec(a[5] as String, a[7] as String);
    });
    when(() => agents.clock).thenReturn(u.clock);
    when(() => arbiter.workSoFar(any())).thenAnswer((_) async => 'WORK');
    when(() => arbiter.diagnose(any(), any())).thenAnswer((_) async => 'DIAG');
  }

  Ladder build() => Ladder(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    ledger: u.ledger,
    attempts: attempts,
    arbiter: arbiter,
    budgetGuard: MockBudgetGuard(),
    agents: agents,
    gateRunner: gateRunner,
  );

  void script({bool passes = false}) {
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
      rungs.add(rung.number);
      if (passes) {
        return LadderResult(rung: rung.number);
      }
      (i.positionalArguments[1] as AttemptTarget).failures.add(
        GateOutcome(1, <String, Object?>{
          'summary': 'x',
          'failure_no': call++,
        }, ''),
      );
      return null;
    });
  }
}

Matcher ladderExhausted(int rung, {bool? overridable}) => throwsA(
  isA<Halt>()
      .having(
        (Halt h) => h.reason,
        'reason',
        contains('still fails after the last rung (rung $rung)'),
      )
      .having((Halt h) => h.exhausted, 'exhausted', isTrue)
      .having(
        (Halt h) => h.overridable,
        'overridable',
        overridable == null ? anything : equals(overridable),
      )
      .having((Halt h) => h.deferrable, 'deferrable', isTrue),
);
