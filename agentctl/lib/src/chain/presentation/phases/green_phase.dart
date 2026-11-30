import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:agentctl/src/chain/presentation/phases/spec_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// The green phase: the implementer makes the pinned tests pass, and a test
/// dispute is arbitrated, then fixed, amended, or overruled.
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

  @override
  int get order => 20;

  @override
  bool appliesTo(Step s) => s.tdd != 'characterize';

  @override
  bool isDone(Step s) => has('green', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final entries = (records.disputes()[s.id] as List?) ?? const [];
    final entry = entries
        .cast<Map<String, Object?>>()
        .where(
          (e) => !(e['dispute'] as Map<String, Object?>).containsKey('gate'),
        )
        .lastOrNull;
    final verdict = (entry?['ruling'] as Map<String, Object?>?)?['verdict'];
    final corrected =
        verdict == 'test_wrong' ||
        verdict == 'spec_wrong' && entry?['amendment'] != null;
    String? ruling = entry == null
        ? null
        : corrected
        ? '${rulingText(entry)}\n\n$correctedNote'
        : rulingText(entry);
    final last = lastFor(s.id);
    if (last?.phase == 'amend' && has('red', step: s.id) && !isDone(s)) {
      await redFix(
        s,
        entry == null
            ? 'The step was amended in ${last!.sha.substring(0, 8)}; '
                  'correct the tests to it.'
            : rulingText(entry),
      );
    }
    int? startRung;
    var first = gateFirst;
    while (true) {
      final ctx = stepContext(
        ws,
        plan,
        s,
        role('implementer'),
        budgets: budgets,
      );
      final r = await ladder.climb(
        key: '${s.id}/green',
        role: role('implementer'),
        inlined: ctx.inlined,
        gate: GateCall.green(topic, s.id).toArgs(),
        arbitrated: true,
        phase: 'green',
        step: s.id,
        gateFirst: first,
        startRung: startRung,
        haltIf: (g) => displayHalt('${s.id}/green', s.id, g),
        packages: dirsOf(ws, s).join(' '),
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **implementer** for step ${s.id} (green phase) of '
                '**$topic**, chain $tag.',
          ),
          (
            'Your task',
            s.tdd == 'none'
                ? 'Carry out every bullet of **Do**. This step has no red phase; '
                      'you may delete test files that only covered deleted code, '
                      'never edit one.'
                : s.tdd == 'refactor'
                ? 'Carry out every bullet of **Do**. This step has no red phase: '
                      'you may move and split code and test files as the step '
                      'says. Every test case keeps its exact name, and you '
                      'never change, weaken or delete an assertion. The '
                      '`verify:` commands must pass.'
                : 'The step\'s tests are committed and frozen. Make them pass '
                      'and finish every bullet of **Do**, without touching any test '
                      'file. Replace every `tdd-stub`.',
          ),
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
        ]),
      );
      if (r.passed) {
        await committer.commitPhase(
          subject: '${commitType(s)}${scopeOf(s)}: ${s.id} green',
          trailers: trailersFor('green', step: s.id, rung: r.rung),
          scope: CommitScope(allowed: inStep(ws, s)),
        );
        return;
      }
      final disputes = records.disputes();
      final count = ((disputes[s.id] as List?)?.length ?? 0) + 1;
      final dispute =
          (r.dispute!.structured?['dispute'] as Map?)
              ?.cast<String, Object?>() ??
          {'claim': r.dispute!.text};
      if (count > budgets.disputesPerStep) {
        throw Halt(
          '${s.id} green',
          'test dispute $count in one step '
              '(`disputes_per_step: ${budgets.disputesPerStep}`)',
          details: [
            fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
            Arbiter.agentReport(r.dispute),
          ].where((t) => t.isNotEmpty).join('\n\n'),
          step: s.id,
        );
      }
      final verdict = await arbiter.arbitrate(s, dispute);
      ledger.record(
        LedgerRow.ruling(step: s.id, verdict: '${verdict['verdict']}'),
      );
      final saved = <String, Object?>{'dispute': dispute, 'ruling': verdict};
      disputes[s.id] = [...((disputes[s.id] as List?) ?? const []), saved];
      records.saveDisputes(disputes);
      final text = rulingText(saved);
      switch (verdict['verdict']) {
        case 'spec_wrong':
          final entry = await specDisputes.amend(
            s,
            dispute,
            verdict,
            phase: 'green',
          );
          s = chain.steps.firstWhere((x) => x.id == s.id);
          final t = rulingText(entry);
          await redFix(s, t);
          ruling = '$t\n\n$correctedNote';
        case 'test_wrong':
          await redFix(s, text);
          ruling = '$text\n\n$correctedNote';
        default:
          ruling = text;
      }
      startRung = r.rung < 1 ? null : r.rung;
      first = false;
    }
  }

  Future<void> redFix(Step s, String ruling) async {
    final ctx = stepContext(ws, plan, s, role('test-writer'), budgets: budgets);
    final r = await ladder.climb(
      key: '${s.id}/green/red-fix',
      role: role('test-writer'),
      inlined: ctx.inlined,
      gate: GateCall.red(topic, s.id, fix: true).toArgs(),
      phase: 'red-fix',
      step: s.id,
      haltIf: (g) => displayHalt('${s.id}/green/red-fix', s.id, g),
      packages: dirsOf(ws, s).join(' '),
      brief: (rung, failures, notes) => sections([
        (
          '',
          'You are the **test-writer** for step ${s.id} of **$topic**. The '
              'arbiter ruled one of your pinned tests wrong.',
        ),
        (
          'Your task',
          'Change only what the ruling says, only in test files. '
              'The implementer\'s work in `lib/` stays as it is.',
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
      scope: CommitScope(allowed: inStep(ws, s), include: (c) => c.isTest),
    );
  }
}
