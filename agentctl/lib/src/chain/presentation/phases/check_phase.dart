import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/phases/gate_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart' show GateOutcome;
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

/// The check phase: the step's check gate, a fixer when it is red, then the
/// step's done commit.
@LazySingleton(as: Phase, scope: 'run')
class CheckPhase with RunAccess implements Phase {
  CheckPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.ladder,
    required this.gateRunner,
    required this.committer,
    required this.support,
    required this.reporter,
    required this.disputes,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Ladder ladder;
  final GateRunner gateRunner;
  final Committer committer;
  final RunSupport support;
  final GitHubReporter reporter;
  final GateDisputes disputes;

  @override
  int get order => 50;

  @override
  bool appliesTo(Step s) => true;

  @override
  bool isDone(Step s) => false;

  /// Check findings only a human may resolve: a fix would commit outside the
  /// step's packages or touch a golden image outside snap.
  /// `lost_cases` and `weakened_tests` of a `tdd: refactor` step too: an agent
  /// may not decide that a case or an assertion can go.
  /// `pubspec_edits` too: dependencies and versions are the plan's.
  static const _humanOnlyCheck = [
    'outside_packages',
    'undeclared_images',
    'lost_cases',
    'weakened_tests',
    'pubspec_edits',
  ];

  Halt? haltFor(Step s, GateOutcome g) {
    final humanOnly = [
      for (final k in _humanOnlyCheck)
        if ((g.json[k] as List?)?.isNotEmpty ?? false) k,
    ];
    if (!g.broken && humanOnly.isEmpty) return null;
    return Halt(
      '${s.id} check',
      g.summary,
      details: fenced(g.feedback, 'json'),
      step: s.id,
    );
  }

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final key = '${s.id}/check';
    // Under self hosting the rules come from the trusted copy in the
    // read-only bin dir, never the worktree's config.yaml.
    final gate = GateCall.check(
      topic,
      s.id,
      config: selfHosting ? p.join(paths.binDir, 'config.yaml') : null,
    ).toArgs();
    final record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: support.clock,
    );
    GateOutcome? g;
    if (record == null || record.key != key || record.role == 'gate') {
      support.markGatePhase(key);
      g = await gateRunner.runGate(gate, key: key);
      final halt = haltFor(s, g);
      if (halt != null) throw halt;
    }
    if (g == null || !g.ok) {
      final red = commits
          .where(
            (c) => c.step == s.id && (c.phase == 'red' || c.phase == 'red-fix'),
          )
          .lastOrNull;
      int? startRung;
      String? ruling;
      var first = false;
      int fixRung;
      while (true) {
        final ctx = stepContext(ws, plan, s, role('fixer'), budgets: budgets);
        final r = await ladder.climb(
          key: key,
          role: role('fixer'),
          inlined: ctx.inlined,
          gate: gate,
          phase: 'fix',
          step: s.id,
          prior: [?g],
          packages: dirsOf(ws, s).join(' '),
          brief: (rung, failures, notes) => sections([
            (
              '',
              'You are the **fixer** for the check of step ${s.id} of '
                  '**$topic**.',
            ),
            (
              'Your task',
              [
                "The step's check gate is red. Fix exactly what it reports, "
                    "inside the step's packages:",
                '- `forbidden`: rewrite the added lines so no `forbid:` or '
                    '`forbid_global:` pattern matches, keeping the behaviour. '
                    'Each pattern is a **Don\'t** of the step or of the project, '
                    'with its reason.',
                if (red != null)
                  '- `missing_cases` / `test_drift`: the tests changed after the '
                      'red commit `${red.sha}`. Restore those test files from it '
                      '(`git show ${red.sha}:<path>`) and make the code pass '
                      'them. Never change a test to fit the code.'
                else
                  '- `missing_cases`: add each listed case, named exactly as '
                      'planned, as one plain string literal.',
                '- `failing_cases` (a `tdd: refactor` step): a test the refactor '
                    'could have broken fails. Make the code pass it; never '
                    'change an assertion.',
                '- `outside_files`: a hand-written file the step\'s `files:` does '
                    'not list changed. Undo that change, unless the step\'s '
                    '**Do** forces it: then return `test_dispute` naming the '
                    'file and the **Do** bullet.',
                'Never delete a test, weaken an assertion or add `//'
                    ' ignore:`. '
                    'Keep the step\'s tests passing.',
              ].join('\n'),
            ),
            (
              'Ground rules',
              groundRules(
                worktree: ws.root,
                writes: true,
                selfCheck: 'check $topic ${s.id}',
              ),
            ),
            ('Arbiter ruling on your gate dispute', ruling ?? ''),
            ('', ctx.text),
            ('What the gate reports', failuresSection(failures)),
            ('Diagnosis of earlier failures', notes ?? ''),
          ]),
          startRung: startRung,
          gateFirst: first,
          arbitrated: true,
          haltIf: (o) => haltFor(s, o),
        );
        if (r.dispute == null) {
          fixRung = r.rung;
          break;
        }
        ruling = await disputes.settle(s, r, phase: 'check', gate: gate);
        first = ruling == null;
        startRung = r.rung < 1 ? null : r.rung;
        s = chain.steps.firstWhere((x) => x.id == s.id, orElse: () => s);
      }
      await committer.commitPhase(
        subject: 'fix${scopeOf(s)}: ${s.id} check',
        trailers: trailersFor('check-fix', step: s.id, rung: fixRung),
        scope: CommitScope(allowed: inStep(ws, s)),
      );
    }
    await committer.commitPhase(
      subject: s.commit,
      body: 'Step ${s.id}: ${s.title}',
      trailers: trailersFor('done', step: s.id),
      scope: CommitScope(allowed: inStep(ws, s)),
    );
    await reporter.syncGitHub('running');
  }
}
