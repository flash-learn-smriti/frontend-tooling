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
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder_attempt.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(scope: 'run')
class Ladder with RunAccess {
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
  final Workspace ws;
  final StatePaths paths;
  final Ledger ledger;
  final LadderAttempt attempts;
  final Arbiter arbiter;
  final BudgetGuard budgetGuard;
  final AgentLauncher agents;
  final GateRunner gateRunner;

  static const String disputeKey = 'agent_dispute';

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
    final List<GateOutcome> failures = <GateOutcome>[...prior];
    bool disputed = false;
    lastAgent = null;
    final List<Rung> rungs = ladderConfig.rungs;
    final int lastRung = min(
      ladderConfig.maxRung(role.name),
      maxRung ?? rungs.length,
    );
    final int firstRung = startRung ?? ladderConfig.startRung(role.name);

    Future<(bool, LadderResult?)> disputeOrClimb() async {
      final Object? dispute = failures.last.json[disputeKey];
      if (dispute != null && disputed) {
        final LadderResult? settled = await settleDispute?.call(failures.last);
        if (settled != null) {
          return (true, settled);
        }
        throw Halt(
          key,
          'two agents in a row dispute the gate',
          details: <String>[
            '$dispute',
            'Last gate result:',
            fenced(failures.last.feedback, 'json'),
            Arbiter.agentReport(lastAgent),
          ].where((String t) => t.isNotEmpty).join('\n\n'),
          step: step,
          overridable: true,
          deferrable: true,
        );
      }
      disputed = dispute != null;
      return (disputed || failures.last.json['agent_blocked'] != null, null);
    }

    int? noProgress(Rung rung) {
      final String fingerprint = failures.last.fingerprint;
      final int seen = failures
          .where((GateOutcome g) => g.fingerprint == fingerprint)
          .length;
      final bool repeated =
          failures.length > 1 &&
          failures[failures.length - 2].fingerprint == fingerprint;
      if (!repeated && seen < budgets.stuckAfter) {
        return null;
      }
      final Rung? other = rungs
          .where(
            (Rung r) =>
                r.number > rung.number &&
                r.number <= lastRung &&
                r.model != rung.model,
          )
          .firstOrNull;
      final bool halting = seen >= budgets.stuckAfter || other == null;
      ledger.record(
        LedgerRow.noProgress(
          key: key,
          rung: rung.number,
          fingerprint: fingerprint,
          action: halting ? 'halt' : 'skip',
        ),
      );
      if (halting) {
        throw Halt(
          key,
          'stuck: the gate failed the same way $seen times',
          details: <String>[
            'Last gate result:',
            fenced(failures.last.feedback, 'json'),
            if (failures.last.report != null)
              'Full report: `${failures.last.report}`',
            Arbiter.agentReport(lastAgent),
          ].where((String t) => t.isNotEmpty).join('\n\n'),
          step: step,
          overridable: true,
          deferrable: true,
        );
      }
      log(
        '  $key: the gate failed the same way again; skipping to rung '
        '${other.number} (${other.model} ${other.effort})',
      );
      return other.number;
    }

    final bool retried = retryUnit == key;
    final bool lastRungOnly = retried && retryExhausted;
    final bool overriding = pendingOverride?.key == key;
    if (retried) {
      retryUnit = null;
      retryExhausted = false;
    }
    gateFirst = gateFirst || retried || overriding;
    if (gateFirst) {
      log(
        retried
            ? '  $key: re-running the gate to retry the halt'
            : overriding
            ? '  $key: running the gate, which is overridden'
            : '  $key: re-running the gate after a human fix',
      );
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
    }
    int from = lastRungOnly ? lastRung : firstRung;
    final int attemptsPerRung = lastRungOnly ? 1 : budgets.attemptsPerRung;
    int attempt = 0;
    final InProgress? record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: agents.clock,
    );
    if (record != null && record.key == key && record.role == role.name) {
      final Rung rung = rungs[min(record.rung, rungs.length) - 1];
      attempt = record.attempt;
      final AgentSpec resumed;
      if (agents.warm(record)) {
        log(
          '  $key: resuming ${role.name} (rung ${rung.number}) session ${record.session}',
        );
        resumed = agents
            .spec(role, rung, key, phase, step, record.session, packages, '')
            .resumed(
              'You were interrupted. Continue your task exactly where you left off.',
            );
      } else {
        log(
          '  $key: session ${record.session} went quiet more than '
          '${budgets.resumeWithinMinutes} minutes ago; ${role.name} (rung '
          '${rung.number}) starts a fresh one',
        );
        final String session = uuid();
        final String text = <String>[
          brief(rung.number, failures, null),
          await arbiter.workSoFar(key),
        ].join('\n\n');
        paths.writeBrief(session, text, inlined);
        resumed = agents.freshSession(
          agents.spec(
            role,
            rung,
            key,
            phase,
            step,
            session,
            packages,
            '$text\n\n---\nWhen you are done, return your structured result.',
          ),
          'when the previous run ended',
        );
      }
      final LadderResult? r = await attempts.attempt(
        resumed,
        key: key,
        rung: rung,
        attempt: attempt,
        gate: gate,
        step: step,
        failures: failures,
        arbitrated: arbitrated,
        haltIf: haltIf,
      );
      if (r != null) {
        return r;
      }
      final LadderResult? settled = (await disputeOrClimb()).$2;
      if (settled != null) {
        return settled;
      }
      from = noProgress(rung) ?? record.rung + 1;
    }
    int number = from;
    while (number <= lastRung) {
      final Rung rung = rungs[number - 1];
      final String? notes =
          diagnoseLast &&
              rung.number == lastRung &&
              rung.number > firstRung &&
              failures.isNotEmpty &&
              !lastRungOnly
          ? await arbiter.diagnose(key, failures)
          : null;
      int next = number + 1;
      for (int i = 0; i < attemptsPerRung; i++) {
        attempt++;
        final String session = uuid();
        final String text = <String>[
          brief(rung.number, failures, notes),
          if (failures.isNotEmpty) await arbiter.workSoFar(key),
        ].join('\n\n');
        paths.writeBrief(session, text, inlined);
        final AgentSpec spec = agents.spec(
          role,
          rung,
          key,
          phase,
          step,
          session,
          packages,
          '$text\n\n---\nWhen you are done, return your structured result.',
        );
        log(
          '  $key: ${role.name} rung ${rung.number} (${rung.model} '
          '${rung.effort}), attempt ${i + 1}/$attemptsPerRung',
        );
        final LadderResult? r = await attempts.attempt(
          spec,
          key: key,
          rung: rung,
          attempt: attempt,
          gate: gate,
          step: step,
          failures: failures,
          arbitrated: arbitrated,
          haltIf: haltIf,
        );
        if (r != null) {
          return r;
        }
        final (bool climbs, LadderResult? settled) = await disputeOrClimb();
        if (settled != null) {
          return settled;
        }
        final int? skipTo = noProgress(rung);
        if (skipTo != null) {
          next = skipTo;
          break;
        }
        if (climbs) {
          break;
        }
      }
      number = next;
    }
    throw Halt(
      key,
      'the gate still fails after the last rung (rung $lastRung)',
      exhausted: true,
      overridable: true,
      deferrable: true,
      details: <String>[
        'Last gate result:',
        fenced(failures.last.feedback, 'json'),
        if (failures.last.report != null)
          'Full report: `${failures.last.report}`',
        Arbiter.agentReport(lastAgent),
      ].where((String t) => t.isNotEmpty).join('\n\n'),
      step: step,
    );
  }
}
