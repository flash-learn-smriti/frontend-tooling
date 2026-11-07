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

/// Runs an agent up the rungs until its gate passes.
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

  /// Where a non-arbitrated agent's dispute rides on its failed gate result.
  static const disputeKey = 'agent_dispute';

  /// Runs [role] up the ladder until [gate] passes: `Budgets.attemptsPerRung`
  /// fresh sessions per rung, each told the latest failure and shown the work
  /// so far. Resumes an interrupted session for [key] first. [prior] failures
  /// are fed to rung 1.
  ///
  /// A `test_dispute` goes back to the caller when [arbitrated]; otherwise it
  /// is fed to the next rung, and a second dispute in a row halts: two agents
  /// agreeing the gate can't pass beats three more rungs and a diagnosis.
  ///
  /// [maxRung] stops this ladder earlier than its role's own last rung, and
  /// [diagnoseLast] false skips the Opus diagnosis before that last rung. A
  /// halt that is the ladder giving up is [Halt.deferrable]. [inlined] lists
  /// the files [brief] holds whole (see [StatePaths.writeBrief]).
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
    List<GateOutcome> prior = const [],
    bool gateFirst = false,
    int? startRung,
    String packages = '',
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
    int? maxRung,
    bool diagnoseLast = true,
    List<String> inlined = const [],
  }) async {
    final failures = [...prior];
    var disputed = false;
    lastAgent = null;
    final rungs = ladderConfig.rungs;
    // [maxRung] caps the role's own last rung for this ladder only. A ladder
    // that gives up is `deferrable`: its caller may leave the work undone.
    final lastRung = min(
      ladderConfig.maxRung(role.name),
      maxRung ?? rungs.length,
    );
    final firstRung = startRung ?? ladderConfig.startRung(role.name);

    /// Whether the next attempt moves up a rung: after a dispute or a
    /// blocked agent, more of the same model won't help.
    bool disputeOrClimb() {
      final dispute = failures.last.json[disputeKey];
      if (dispute != null && disputed) {
        throw Halt(
          key,
          'two agents in a row dispute the gate',
          details: [
            '$dispute',
            'Last gate result:',
            fenced(failures.last.feedback, 'json'),
            Arbiter.agentReport(lastAgent),
          ].where((t) => t.isNotEmpty).join('\n\n'),
          step: step,
          overridable: true,
          deferrable: true,
        );
      }
      disputed = dispute != null;
      return disputed || failures.last.json['agent_blocked'] != null;
    }

    /// The rung to continue at when the last failure is no news: identical
    /// to the previous attempt's, the rest of this model is skipped. A
    /// failure seen `Budgets.stuckAfter` times, or with no other model left
    /// to try, halts. Null when the attempt got somewhere else.
    int? noProgress(Rung rung) {
      final fingerprint = failures.last.fingerprint;
      final seen = failures.where((g) => g.fingerprint == fingerprint).length;
      final repeated =
          failures.length > 1 &&
          failures[failures.length - 2].fingerprint == fingerprint;
      if (!repeated && seen < budgets.stuckAfter) return null;
      final other = rungs
          .where(
            (r) =>
                r.number > rung.number &&
                r.number <= lastRung &&
                r.model != rung.model,
          )
          .firstOrNull;
      final halting = seen >= budgets.stuckAfter || other == null;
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
          details: [
            'Last gate result:',
            fenced(failures.last.feedback, 'json'),
            if (failures.last.report != null)
              'Full report: `${failures.last.report}`',
            Arbiter.agentReport(lastAgent),
          ].where((t) => t.isNotEmpty).join('\n\n'),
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

    // A retried halt starts from the gate, for the failure and the work its
    // attempts left; a spent ladder goes straight to its last rung, once.
    final retried = retryUnit == key;
    final lastRungOnly = retried && retryExhausted;
    final overriding = pendingOverride?.key == key;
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
      final g = await gateRunner.runGate(gate, key: key);
      if (g.ok) return const LadderResult(rung: 0);
      final halt = haltIf?.call(g);
      if (halt != null) throw halt;
      failures.add(g);
    }
    var from = lastRungOnly ? lastRung : firstRung;
    final attemptsPerRung = lastRungOnly ? 1 : budgets.attemptsPerRung;
    var attempt = 0;
    final record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: agents.clock,
    );
    if (record != null && record.key == key && record.role == role.name) {
      final rung = rungs[min(record.rung, rungs.length) - 1];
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
        final session = uuid();
        final text = [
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
      final r = await attempts.attempt(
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
      if (r != null) return r;
      disputeOrClimb();
      from = noProgress(rung) ?? record.rung + 1;
    }
    var number = from;
    while (number <= lastRung) {
      final rung = rungs[number - 1];
      // Only a ladder that got past its first rung has failures to diagnose.
      final notes =
          diagnoseLast &&
              rung.number == lastRung &&
              rung.number > firstRung &&
              failures.isNotEmpty &&
              !lastRungOnly
          ? await arbiter.diagnose(key, failures)
          : null;
      var next = number + 1;
      for (var i = 0; i < attemptsPerRung; i++) {
        attempt++;
        final session = uuid();
        final text = [
          brief(rung.number, failures, notes),
          if (failures.isNotEmpty) await arbiter.workSoFar(key),
        ].join('\n\n');
        paths.writeBrief(session, text, inlined);
        final spec = agents.spec(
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
        final r = await attempts.attempt(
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
        if (r != null) return r;
        final climbs = disputeOrClimb();
        final skipTo = noProgress(rung);
        if (skipTo != null) {
          next = skipTo;
          break;
        }
        if (climbs) break;
      }
      number = next;
    }
    throw Halt(
      key,
      'the gate still fails after the last rung (rung $lastRung)',
      exhausted: true,
      overridable: true,
      deferrable: true,
      details: [
        'Last gate result:',
        fenced(failures.last.feedback, 'json'),
        if (failures.last.report != null)
          'Full report: `${failures.last.report}`',
        Arbiter.agentReport(lastAgent),
      ].where((t) => t.isNotEmpty).join('\n\n'),
      step: step,
    );
  }
}
