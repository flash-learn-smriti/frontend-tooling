import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/phases/gate_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/green_phase_task.dart';
import 'package:agentctl/src/chain/presentation/phases/record_ruling.dart';
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:agentctl/src/chain/presentation/phases/spec_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

// quality-ignore: cohesion — GreenPhase must expose the Phase overrides, and its implementer prompt builder reads the workspace root
// quality-ignore: dependency-fan-out — GreenPhase sequences the ladder, arbiter, gate runner and dispute collaborators

@LazySingleton(as: Phase, scope: 'run')
class GreenPhase with RunAccess implements Phase {
  GreenPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.ledger,
    required this.ladder,
    required this.arbiter,
    required this.committer,
    required this.records,
    required this.specDisputes,
    required this.gateDisputes,
    required this.gateRunner,
    required this.paths,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Ledger ledger;
  final Ladder ladder;
  final Arbiter arbiter;
  final Committer committer;
  final RunRecords records;
  final SpecDisputes specDisputes;
  final GateDisputes gateDisputes;
  final GateRunner gateRunner;
  final StatePaths paths;

  @override
  int get order => 20;

  @override
  bool appliesTo(Step s) => s.tdd != 'characterize';

  @override
  bool isDone(Step s) => has('green', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final Map<String, Object?>? entry = _latestTestDispute(s.id);
    String? ruling = _priorRuling(entry);
    await _correctAmendedTests(s, entry);
    int? startRung;
    bool first = gateFirst;
    while (true) {
      final StepBrief ctx = stepContext(
        ws,
        plan,
        s,
        role('implementer'),
        budgets: budgets,
      );
      final List<String> gate = GateCall.green(
        topic,
        s.id,
        config: selfHosting ? p.posix.join(paths.binDir, 'config.yaml') : null,
      ).toArgs();
      final LadderResult r = await ladder.climb(
        key: '${s.id}/green',
        role: role('implementer'),
        inlined: ctx.inlined,
        gate: gate,
        arbitrated: true,
        phase: 'green',
        step: s.id,
        gateFirst: first,
        startRung: startRung,
        haltIf: (GateOutcome g) => displayHalt('${s.id}/green', s.id, g),
        packages: dirsOf(ws, s).join(' '),
        brief: (int rung, List<GateOutcome> failures, String? notes) =>
            _implementerBrief(s, ctx, ruling, failures, notes),
      );
      if (r.passed) {
        await committer.commitPhase(
          subject: '${commitType(s)}${scopeOf(s)}: ${s.id} green',
          trailers: trailersFor('green', step: s.id, rung: r.rung),
          scope: CommitScope(allowed: inStep(ws, s)),
        );
        return;
      }
      final GateOutcome? testFailure = r.testFailure;
      if (testFailure != null) {
        await _autoRedFix(s, testFailure);
        startRung = _resumeRung(r);
        first = false;
        continue;
      }
      if (await _disputesDiff(s, r, gate)) {
        ruling = await gateDisputes.settle(s, r, phase: 'green', gate: gate);
        first = ruling == null;
        startRung = _resumeRung(r);
        s = chain.steps.firstWhere((Step x) => x.id == s.id, orElse: () => s);
        continue;
      }
      final Map<String, Object?> saved = await _arbitrateTest(s, r);
      final (Step, String) next = await _applyRuling(s, saved);
      s = next.$1;
      ruling = next.$2;
      startRung = _resumeRung(r);
      first = false;
    }
  }

  Map<String, Object?>? _latestTestDispute(String stepId) {
    final List<dynamic> entries =
        (records.disputes()[stepId] as List<Object?>?) ?? const <dynamic>[];
    return entries
        .cast<Map<String, Object?>>()
        .where(
          (Map<String, Object?> e) =>
              !(e['dispute']! as Map<String, Object?>).containsKey('gate'),
        )
        .lastOrNull;
  }

  Future<void> _correctAmendedTests(Step s, Map<String, Object?>? entry) async {
    final TrailerCommit? last = lastFor(s.id);
    if (last?.phase != 'amend' || !has('red', step: s.id) || isDone(s)) {
      return;
    }
    await redFix(
      s,
      entry == null
          ? 'The step was amended in ${last!.sha.substring(0, 8)}; '
                'correct the tests to it.'
          : rulingText(entry),
    );
  }

  String _implementerBrief(
    Step s,
    StepBrief ctx,
    String? ruling,
    List<GateOutcome> failures,
    String? notes,
  ) => sections(<(String, String)>[
    (
      '',
      'You are the **implementer** for step ${s.id} (green phase) of '
          '**$topic**, chain $tag.',
    ),
    ('Your task', greenTask(s)),
    (
      'Ground rules',
      groundRules(
        worktree: ws.root,
        writes: true,
        selfCheck: 'green $topic ${s.id}',
      ),
    ),
    ('Arbiter ruling on your test dispute', ruling ?? ''),
    ('', ctx.text),
    ('Previous attempts', failuresSection(failures)),
    ('Diagnosis of earlier failures', notes ?? ''),
  ]);

  Future<void> _autoRedFix(Step s, GateOutcome testFailure) async {
    // ponytail: Auto red-fixes and arbitrated disputes each count against
    // `disputes_per_step` separately, so a step can spend its budget on both.
    final int autoFixes = _autoRedFixCount(s) + 1;
    if (autoFixes > budgets.disputesPerStep) {
      throw Halt(
        '${s.id} green',
        'test-side green failure $autoFixes in one step '
            '(`disputes_per_step: ${budgets.disputesPerStep}`)',
        details: testFailure.failingErrors.join('\n'),
        step: s.id,
      );
    }
    ledger.record(
      LedgerRow.gate(
        gate: 'green/auto-red-fix',
        ok: false,
        exit: testFailure.exitCode,
        summary: testFailure.summary,
        seconds: 0,
        key: '${s.id}/green',
      ),
    );
    await redFix(s, _testSideRuling(testFailure.failingErrors));
  }

  int _autoRedFixCount(Step s) => ledger
      .rows()
      .whereType<GateRow>()
      .where(
        (GateRow row) =>
            row.gate == 'green/auto-red-fix' && row.key == '${s.id}/green',
      )
      .length;

  Future<Map<String, Object?>> _arbitrateTest(Step s, LadderResult r) async {
    final Map<String, Object?> disputes = records.disputes();
    final int count = records.countedDisputes(s.id) + 1;
    final Map<String, Object?> dispute = _disputeOf(r);
    if (count > budgets.disputesPerStep) {
      throw Halt(
        '${s.id} green',
        'test dispute $count in one step '
            '(`disputes_per_step: ${budgets.disputesPerStep}`)',
        details: <String>[
          fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
          Arbiter.agentReport(r.dispute),
        ].where((String t) => t.isNotEmpty).join('\n\n'),
        step: s.id,
      );
    }
    final Map<String, Object?> verdict = await arbiter.arbitrate(s, dispute);
    return recordRuling(
      ledger: ledger,
      records: records,
      disputes: disputes,
      ruling: DisputeVerdict(step: s.id, dispute: dispute, verdict: verdict),
    );
  }

  Future<(Step, String)> _applyRuling(
    Step s,
    Map<String, Object?> saved,
  ) async {
    final Map<String, Object?> dispute =
        saved['dispute']! as Map<String, Object?>;
    final Map<String, Object?> verdict =
        saved['ruling']! as Map<String, Object?>;
    final String text = rulingText(saved);
    switch (verdict['verdict']) {
      case 'spec_wrong':
        final Map<String, Object?> entry = await specDisputes.amend(
          s,
          dispute,
          verdict,
          phase: 'green',
        );
        final Step amended = chain.steps.firstWhere((Step x) => x.id == s.id);
        final String t = rulingText(entry);
        await redFix(amended, t);
        return (amended, '$t\n\n$correctedNote');
      case 'test_wrong':
        await redFix(s, text);
        return (s, '$text\n\n$correctedNote');
      default:
        return (s, text);
    }
  }

  // ponytail: green names a diff verdict only once tests, stubs and verify pass, so a dispute
  // raised before that with no such earlier attempt (a forced edit never made, reverted, or
  // left unfinished) takes the test-dispute path, whose arbiter can still rule spec_wrong.
  Future<bool> _disputesDiff(Step s, LadderResult r, List<String> gate) async {
    if (r.lastFailure?.failedOnDiff ?? false) {
      return true;
    }
    final GateOutcome now = await gateRunner.runGate(
      gate,
      key: '${s.id}/green/dispute',
    );
    final Halt? halt = displayHalt('${s.id}/green', s.id, now);
    if (halt != null) {
      throw halt;
    }
    return now.failedOnDiff;
  }

  Future<void> redFix(Step s, String ruling) async {
    final StepBrief ctx = stepContext(
      ws,
      plan,
      s,
      role('test-writer'),
      budgets: budgets,
    );
    final LadderResult r = await ladder.climb(
      key: '${s.id}/green/red-fix',
      role: role('test-writer'),
      inlined: ctx.inlined,
      gate: GateCall.red(topic, s.id, fix: true).toArgs(),
      phase: 'red-fix',
      step: s.id,
      haltIf: (GateOutcome g) => displayHalt('${s.id}/green/red-fix', s.id, g),
      packages: dirsOf(ws, s).join(' '),
      brief: (int rung, List<GateOutcome> failures, String? notes) =>
          sections(<(String, String)>[
            (
              '',
              'You are the **test-writer** for step ${s.id} of **$topic**. One '
                  'of your pinned tests is wrong.',
            ),
            (
              'Your task',
              'Change only what the ruling says, only in test files. '
                  "The implementer's work in `lib/` stays as it is.",
            ),
            ('Ruling', ruling),
            (
              'Ground rules',
              groundRules(
                worktree: ws.root,
                writes: true,
                selfCheck: 'red $topic ${s.id} --fix',
              ),
            ),
            ('', ctx.text),
            ('Previous attempts', failuresSection(failures)),
          ]),
    );
    await committer.commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} correct a pinned test',
      trailers: trailersFor('red-fix', step: s.id, rung: r.rung),
      scope: CommitScope(
        allowed: inStep(ws, s),
        include: (Change c) => c.isTest,
      ),
    );
  }
}

String? _priorRuling(Map<String, Object?>? entry) {
  if (entry == null) {
    return null;
  }
  final Object? verdict =
      (entry['ruling'] as Map<String, Object?>?)?['verdict'];
  final bool corrected =
      verdict == 'test_wrong' ||
      verdict == 'spec_wrong' && entry['amendment'] != null;
  return corrected
      ? '${rulingText(entry)}\n\n$correctedNote'
      : rulingText(entry);
}

int? _resumeRung(LadderResult r) => r.rung < 1 ? null : r.rung;

Map<String, Object?> _disputeOf(LadderResult r) =>
    (r.dispute!.structured?['dispute'] as Map<Object?, Object?>?)
        ?.cast<String, Object?>() ??
    <String, Object?>{'claim': r.dispute!.text};

String _testSideRuling(List<String> errors) =>
    'The green run failed only on test setup, not on the behaviour. Fix '
    'these errors in the pinned tests:\n\n'
    '${errors.map((String e) => '- $e').join('\n')}';
