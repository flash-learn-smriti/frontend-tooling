import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/repo.dart';
import 'package:agentctl/src/orchestrator/roles.dart' show role;
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:injectable/injectable.dart';

/// The green phase: the implementer makes the pinned tests pass, and a test
/// dispute is arbitrated, then fixed, opened as a spec defect, or overruled.
@LazySingleton(as: Phase, scope: 'run')
class GreenPhase with RunAccess implements Phase {
  GreenPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.repo,
    required this.github,
    required this.ledger,
    required this.ladder,
    required this.arbiter,
    required this.committer,
    required this.records,
    required this.reporter,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Repo repo;
  final GitHub github;
  final Ledger ledger;
  final Ladder ladder;
  final Arbiter arbiter;
  final Committer committer;
  final RunRecords records;
  final GitHubReporter reporter;

  @override
  int get order => 20;

  @override
  bool appliesTo(Step s) => s.tdd != 'characterize';

  @override
  bool isDone(Step s) => has('green', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    String? ruling;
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
      disputes[s.id] = [
        ...((disputes[s.id] as List?) ?? const []),
        {'dispute': dispute, 'ruling': verdict},
      ];
      records.saveDisputes(disputes);
      final text =
          '**${verdict['verdict']}** (${verdict['authority']}): '
          '${verdict['reasoning']}\n\n${verdict['instructions']}';
      switch (verdict['verdict']) {
        case 'spec_wrong':
          await openSpecDefect(s, dispute, verdict);
          throw Halt(
            '${s.id} green',
            'the arbiter ruled the spec wrong; a spec-defect issue is open',
            details: text,
            step: s.id,
          );
        case 'test_wrong':
          await redFix(s, text);
          ruling = '$text\n\nThe test has been corrected accordingly.';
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

  Future<void> openSpecDefect(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict,
  ) async {
    final body = repo.templates.render('spec-defect-issue', {
      'step': s.id,
      'chain': tag,
      'topic': topic,
      'reasoning': '${verdict['reasoning']}',
      'authority': '${verdict['authority']}',
      'instructions': '${verdict['instructions']}',
      'test_file': '${dispute['test_file'] ?? ''}',
      'case': '${dispute['case'] ?? ''}',
      'claim': '${dispute['claim'] ?? ''}',
      'spec_quote': '${dispute['spec_quote'] ?? ''}',
      'step_url': await reporter.blobUrl(s.path),
      'plan_url': await reporter.blobUrl('${plan.dir}/plan.md'),
      'requirements_url': await reporter.blobUrl(plan.requirements),
      'pr_url': pr?.url ?? '',
    });
    final issue = await github
        .createIssue(
          title: '[$topic] Spec defect in ${s.id}: ${s.title}',
          body: body,
          labels: ['spec-defect'],
          assignMe: true,
        )
        .orThrow();
    if (featureIssue != null) {
      await github.addSubIssue(featureIssue!, issue.number).orThrow();
    }
    log('  spec-defect issue: ${issue.url}');
  }
}
