import 'dart:math' hide log;

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/agents/attempt_target.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

// quality-ignore: dependency-fan-out — LadderClimb is one climb state machine, and its eight dependency types are the per-climb inputs it cannot drop

abstract interface class LadderHost {
  Budgets get budgets;
  LadderConfig get ladderConfig;
  Log get log;
  Ledger get ledger;
  StatePaths get paths;
  Workspace get ws;
  AgentLauncher get agents;
  Arbiter get arbiter;
  AgentOutcome? get lastAgent;

  Future<LadderResult?> attempt(
    AgentSpec spec,
    AttemptTarget target, {
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
  });
}

class LadderClimb {
  LadderClimb({
    required this.ladder,
    required this.key,
    required this.role,
    required this.gate,
    required this.phase,
    required this.step,
    required this.brief,
    required this.failures,
    required this.arbitrated,
    required this.haltIf,
    required this.settleDispute,
    required this.inlined,
    required this.packages,
    required this.diagnoseLast,
    required this.rungs,
    required this.lastRung,
    required this.firstRung,
  });

  static const String disputeKey = 'agent_dispute';

  final LadderHost ladder;
  final String key;
  final Role role;
  final List<String> gate;
  final String phase;
  final String step;
  final String Function(int rung, List<GateOutcome> failures, String? notes)
  brief;
  final List<GateOutcome> failures;
  final bool arbitrated;
  final Halt? Function(GateOutcome g)? haltIf;
  final Future<LadderResult?> Function(GateOutcome last)? settleDispute;
  final List<String> inlined;
  final String packages;
  final bool diagnoseLast;
  final List<Rung> rungs;
  final int lastRung;
  final int firstRung;

  bool disputed = false;
  bool lastRungOnly = false;
  int attemptsPerRung = 0;
  int attempt = 0;

  Future<LadderResult> run({required bool lastRungOnly}) async {
    this.lastRungOnly = lastRungOnly;
    int from = lastRungOnly ? lastRung : firstRung;
    attemptsPerRung = lastRungOnly ? 1 : ladder.budgets.attemptsPerRung;
    attempt = 0;
    final InProgress? record = InProgress.load(
      ladder.paths.inProgress,
      files: ladder.ws.files,
      clock: ladder.agents.clock,
    );
    if (record != null && record.key == key && record.role == role.name) {
      final (LadderResult? resumed, int next) = await _resume(record);
      if (resumed != null) {
        return resumed;
      }
      from = next;
    }
    final LadderResult? climbed = await _rungs(from);
    if (climbed != null) {
      return climbed;
    }
    throw _exhaustedHalt();
  }

  Future<(LadderResult?, int)> _resume(InProgress record) async {
    final Rung rung = rungs[min(record.rung, rungs.length) - 1];
    attempt = record.attempt;
    final AgentSpec resumed;
    if (ladder.agents.warm(record)) {
      ladder.log(
        '  $key: resuming ${role.name} (rung ${rung.number}) session ${record.session}',
      );
      resumed = ladder.agents
          .spec(role, rung, key, phase, step, record.session, packages, '')
          .resumed(
            'You were interrupted. Continue your task exactly where you left off.',
          );
    } else {
      resumed = await _freshAfterQuiet(record, rung);
    }
    final LadderResult? r = await _attempt(resumed, rung);
    if (r != null) {
      return (r, 0);
    }
    final LadderResult? settled = (await disputeOrClimb()).$2;
    if (settled != null) {
      return (settled, 0);
    }
    return (null, noProgress(rung) ?? record.rung + 1);
  }

  Future<AgentSpec> _freshAfterQuiet(InProgress record, Rung rung) async {
    ladder.log(
      '  $key: session ${record.session} went quiet more than '
      '${ladder.budgets.resumeWithinMinutes} minutes ago; ${role.name} (rung '
      '${rung.number}) starts a fresh one',
    );
    final String session = uuid();
    final String text = <String>[
      brief(rung.number, failures, null),
      await ladder.arbiter.workSoFar(key),
    ].join('\n\n');
    ladder.paths.writeBrief(session, text, inlined);
    return ladder.agents.freshSession(
      ladder.agents.spec(
        role,
        rung,
        key,
        phase,
        step,
        session,
        packages,
        _promptFor(text),
      ),
      'when the previous run ended',
    );
  }

  Future<LadderResult?> _rungs(int from) async {
    int number = from;
    while (number <= lastRung) {
      final Rung rung = rungs[number - 1];
      final String? notes = await _notesFor(rung);
      int next = number + 1;
      for (int i = 0; i < attemptsPerRung; i++) {
        attempt++;
        final AgentSpec spec = await _freshSpec(rung, notes);
        ladder.log(
          '  $key: ${role.name} rung ${rung.number} (${rung.model} '
          '${rung.effort}), attempt ${i + 1}/$attemptsPerRung',
        );
        final LadderResult? r = await _attempt(spec, rung);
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
    return null;
  }

  Future<String?> _notesFor(Rung rung) async {
    final bool lastOfClimb =
        diagnoseLast && rung.number == lastRung && rung.number > firstRung;
    final bool hasFailures = failures.isNotEmpty && !lastRungOnly;
    if (!lastOfClimb || !hasFailures) {
      return null;
    }
    return ladder.arbiter.diagnose(key, failures);
  }

  Future<AgentSpec> _freshSpec(Rung rung, String? notes) async {
    final String session = uuid();
    final String text = <String>[
      brief(rung.number, failures, notes),
      if (failures.isNotEmpty) await ladder.arbiter.workSoFar(key),
    ].join('\n\n');
    ladder.paths.writeBrief(session, text, inlined);
    return ladder.agents.spec(
      role,
      rung,
      key,
      phase,
      step,
      session,
      packages,
      _promptFor(text),
    );
  }

  static String _promptFor(String text) =>
      '$text\n\n---\nWhen you are done, return your structured result.';

  Future<LadderResult?> _attempt(AgentSpec spec, Rung rung) => ladder.attempt(
    spec,
    AttemptTarget(
      key: key,
      rung: rung,
      attempt: attempt,
      gate: gate,
      step: step,
      failures: failures,
    ),
    arbitrated: arbitrated,
    haltIf: haltIf,
  );

  Future<(bool, LadderResult?)> disputeOrClimb() async {
    final Object? dispute = failures.last.json[disputeKey];
    if (dispute != null && disputed) {
      final LadderResult? settled = await settleDispute?.call(failures.last);
      if (settled != null) {
        return (true, settled);
      }
      throw _disputeHalt(dispute);
    }
    disputed = dispute != null;
    return (disputed || failures.last.json['agent_blocked'] != null, null);
  }

  Halt _disputeHalt(Object dispute) => Halt(
    key,
    'two agents in a row dispute the gate',
    details: <String>[
      '$dispute',
      'Last gate result:',
      fenced(failures.last.feedback, 'json'),
      Arbiter.agentReport(ladder.lastAgent),
    ].where((String t) => t.isNotEmpty).join('\n\n'),
    step: step,
    overridable: true,
    deferrable: true,
  );

  int? noProgress(Rung rung) {
    final String fingerprint = failures.last.fingerprint;
    final int seen = failures
        .where((GateOutcome g) => g.fingerprint == fingerprint)
        .length;
    final bool repeated =
        failures.length > 1 &&
        failures[failures.length - 2].fingerprint == fingerprint;
    if (!repeated && seen < ladder.budgets.stuckAfter) {
      return null;
    }
    final Rung? other = _nextModelRung(rung);
    final bool halting = seen >= ladder.budgets.stuckAfter || other == null;
    ladder.ledger.record(
      LedgerRow.noProgress(
        key: key,
        rung: rung.number,
        fingerprint: fingerprint,
        action: halting ? 'halt' : 'skip',
      ),
    );
    if (halting) {
      throw _stuckHalt(seen);
    }
    ladder.log(
      '  $key: the gate failed the same way again; skipping to rung '
      '${other.number} (${other.model} ${other.effort})',
    );
    return other.number;
  }

  Rung? _nextModelRung(Rung rung) => rungs
      .where(
        (Rung r) =>
            r.number > rung.number &&
            r.number <= lastRung &&
            r.model != rung.model,
      )
      .firstOrNull;

  Halt _stuckHalt(int seen) => Halt(
    key,
    'stuck: the gate failed the same way $seen times',
    details: _gateDetails(),
    step: step,
    overridable: true,
    deferrable: true,
  );

  Halt _exhaustedHalt() => Halt(
    key,
    'the gate still fails after the last rung (rung $lastRung)',
    exhausted: true,
    overridable: true,
    deferrable: true,
    details: _gateDetails(),
    step: step,
  );

  String _gateDetails() => <String>[
    'Last gate result:',
    fenced(failures.last.feedback, 'json'),
    if (failures.last.report != null) 'Full report: `${failures.last.report}`',
    Arbiter.agentReport(ladder.lastAgent),
  ].where((String t) => t.isNotEmpty).join('\n\n');
}
