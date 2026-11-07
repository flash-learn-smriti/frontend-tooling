import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import 'mocks.dart';
import 'run_unit.dart';

/// An [AgentSpec] carrying [session] and [prompt], as the stubbed launcher
/// returns it.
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

/// The mocked collaborators of a [Ladder] and the stubs the Ladder tests share.
class LadderHarness {
  LadderHarness() : u = RunUnit();

  RunUnit u;
  final attempts = MockLadderAttempt();
  final arbiter = MockArbiter();
  final agents = MockAgentLauncher();
  final gateRunner = MockGateRunner();

  /// The rung number of every scripted attempt, in order.
  final rungs = <int>[];

  /// Registers the fallback values the argument matchers need.
  static void registerFallbacks() {
    registerFallbackValue(roles['implementer']!);
    registerFallbackValue(const Rung(1, 'sonnet', 'low'));
    registerFallbackValue(GateOutcome(1, {}, ''));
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

  /// Stubs the launcher's `spec` and the arbiter's `workSoFar` and `diagnose`.
  void stubCollaborators() {
    when(
      () => agents.spec(any(), any(), any(), any(), any(), any(), any(), any()),
    ).thenAnswer((i) {
      final a = i.positionalArguments;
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

  /// Every attempt fails differently, or passes when [passes].
  void script({bool passes = false}) {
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
      rungs.add(rung.number);
      if (passes) return LadderResult(rung: rung.number);
      (i.namedArguments[#failures] as List<GateOutcome>).add(
        GateOutcome(1, {'summary': 'x', 'failure_no': call++}, ''),
      );
      return null;
    });
  }
}

/// Matches the deferrable halt of a ladder still failing at [rung]; checks
/// `overridable` only when it is given.
Matcher ladderExhausted(int rung, {bool? overridable}) => throwsA(
  isA<Halt>()
      .having(
        (h) => h.reason,
        'reason',
        contains('still fails after the last rung (rung $rung)'),
      )
      .having((h) => h.exhausted, 'exhausted', isTrue)
      .having(
        (h) => h.overridable,
        'overridable',
        overridable == null ? anything : equals(overridable),
      )
      .having((h) => h.deferrable, 'deferrable', isTrue),
);
