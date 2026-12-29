import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/agents/attempt_target.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder_climb.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — LadderAttempt runs one attempt against the gate, so it needs the ledger, agent launcher, gate runner and budget guard

@LazySingleton(scope: 'run')
class LadderAttempt with RunAccess {
  LadderAttempt({
    required this.ctx,
    required this.store,
    required this.ledger,
    required this.agents,
    required this.gateRunner,
    required this.budgetGuard,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Ledger ledger;
  final AgentLauncher agents;
  final GateRunner gateRunner;
  final BudgetGuard budgetGuard;

  Future<LadderResult?> attempt(
    AgentSpec spec,
    AttemptTarget target, {
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
  }) async {
    final String key = target.key;
    final Rung rung = target.rung;
    final int attempt = target.attempt;
    final List<String> gate = target.gate;
    final String step = target.step;
    final List<GateOutcome> failures = target.failures;
    final AgentOutcome o = await agents.runAgent(
      spec,
      key: key,
      rung: rung.number,
      attempt: attempt,
    );
    lastAgent = o;
    final bool disputes = o.status == 'test_dispute';
    if (disputes && arbitrated) {
      return LadderResult(
        rung: rung.number,
        dispute: o,
        lastFailure: failures.lastOrNull,
      );
    }
    // ponytail: A run stopped at its token limit may still have finished the
    // work, so the gate runs anyway.
    final GateOutcome g = await gateRunner.runGate(gate, key: key);
    if (g.ok) {
      return passed(key, rung.number, failures);
    }
    final Halt? halt = haltIf?.call(g);
    if (halt != null) {
      throw halt;
    }
    if (g.broken) {
      throw _brokenHalt(key, g, step);
    }
    if (g.failingErrors.isNotEmpty) {
      return LadderResult(rung: rung.number, testFailure: g);
    }
    if (o.subtype == 'budget_exceeded') {
      _checkOverruns(key, step, g);
      g.json['agent_budget'] =
          'The previous attempt was stopped at its ${budgets.runTokens}-token '
          'limit before it finished.';
    }
    _noteAgentState(o, g, disputes);
    failures.add(g);
    return null;
  }

  void _checkOverruns(String key, String step, GateOutcome g) {
    final Iterable<AgentRow> overruns = budgetGuard
        .runs(key)
        .where((AgentRow r) => r.subtype == 'budget_exceeded');
    if (overruns.length >= budgets.overruns) {
      throw budgetGuard.tooBig(
        key,
        step,
        '${overruns.length} runs went over the ${budgets.runTokens}-token '
        'run limit',
        g,
      );
    }
  }

  static void _noteAgentState(AgentOutcome o, GateOutcome g, bool disputes) {
    if (o.status == 'blocked') {
      g.json['agent_blocked'] = o.structured?['notes'] ?? o.text;
    }
    if (disputes) {
      g.json[LadderClimb.disputeKey] = <Object?>[
        o.structured?['summary'],
        o.structured?['notes'],
      ].whereType<String>().join('\n\n');
    }
  }

  static Halt _brokenHalt(String key, GateOutcome g, String step) => Halt(
    key,
    <String>[
      'the gate could not run (exit code ${g.exitCode})',
      g.summary,
      tail(g.raw, 10),
    ].where((String p) => p.trim().isNotEmpty).join(': '),
    details: tail(g.raw, 30),
    step: step,
  );

  LadderResult passed(String key, int rung, List<GateOutcome> failures) {
    ledger.record(
      LedgerRow.pass(
        key: key,
        rung: rung,
        lastFailure: failures.isEmpty ? null : failures.last.summary,
      ),
    );
    return LadderResult(rung: rung);
  }
}
