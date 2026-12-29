import 'dart:math' hide log;

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/agents/attempt_target.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder_attempt.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder_climb.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — Ladder is the climb orchestrator and wires attempts, arbiter, budget guard, agent launcher and gate runner together
// quality-ignore: parameter-count — climb is called from seven phase, gate and review files with these named options, so the option list stays flat for each caller

@LazySingleton(scope: 'run')
class Ladder with RunAccess implements LadderHost {
  Ladder({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.ledger,
    required this.attempts,
    required this.arbiter,
    required this.budgetGuard,
    required this.agents,
    required this.gateRunner,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  @override
  final Workspace ws;
  @override
  final StatePaths paths;
  @override
  final Ledger ledger;
  final LadderAttempt attempts;
  @override
  final Arbiter arbiter;
  final BudgetGuard budgetGuard;
  @override
  final AgentLauncher agents;
  final GateRunner gateRunner;

  static const String disputeKey = LadderClimb.disputeKey;

  @override
  Future<LadderResult?> attempt(
    AgentSpec spec,
    AttemptTarget target, {
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
  }) => attempts.attempt(spec, target, arbitrated: arbitrated, haltIf: haltIf);

  Future<LadderResult> climb({
    required String key,
    required Role role,
    required List<String> gate,
    required String phase,
    required String step,
    required String Function(
      int rung,
      List<GateOutcome> failures,
      String? notes,
    )
    brief,
    List<GateOutcome> prior = const <GateOutcome>[],
    bool gateFirst = false,
    int? startRung,
    String packages = '',
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
    int? maxRung,
    bool diagnoseLast = true,
    List<String> inlined = const <String>[],
    Future<LadderResult?> Function(GateOutcome last)? settleDispute,
  }) async {
    lastAgent = null;
    final bool retried = retryUnit == key;
    final bool lastRungOnly = retried && retryExhausted;
    final bool overriding = pendingOverride?.key == key;
    if (retried) {
      retryUnit = null;
      retryExhausted = false;
    }
    final List<GateOutcome> failures = <GateOutcome>[...prior];
    if (gateFirst || retried || overriding) {
      final LadderResult? gated = await _rerunGate(
        key,
        gate,
        haltIf,
        failures,
        _rerunReason(retried, overriding),
      );
      if (gated != null) {
        return gated;
      }
    }
    final List<Rung> rungs = ladderConfig.rungs;
    final LadderClimb climb = LadderClimb(
      ladder: this,
      key: key,
      role: role,
      gate: gate,
      phase: phase,
      step: step,
      brief: brief,
      failures: failures,
      arbitrated: arbitrated,
      haltIf: haltIf,
      settleDispute: settleDispute,
      inlined: inlined,
      packages: packages,
      diagnoseLast: diagnoseLast,
      rungs: rungs,
      lastRung: min(ladderConfig.maxRung(role.name), maxRung ?? rungs.length),
      firstRung: startRung ?? ladderConfig.startRung(role.name),
    );
    return climb.run(lastRungOnly: lastRungOnly);
  }

  Future<LadderResult?> _rerunGate(
    String key,
    List<String> gate,
    Halt? Function(GateOutcome g)? haltIf,
    List<GateOutcome> failures,
    String reason,
  ) async {
    log('  $key: $reason');
    final GateOutcome g = await gateRunner.runGate(gate, key: key);
    if (g.ok) {
      return const LadderResult(rung: 0);
    }
    final Halt? halt = haltIf?.call(g);
    if (halt != null) {
      throw halt;
    }
    if (g.failingErrors.isNotEmpty) {
      return LadderResult(rung: 0, testFailure: g);
    }
    failures.add(g);
    return null;
  }

  static String _rerunReason(bool retried, bool overriding) {
    if (retried) {
      return 're-running the gate to retry the halt';
    }
    if (overriding) {
      return 'running the gate, which is overridden';
    }
    return 're-running the gate after a human fix';
  }
}
