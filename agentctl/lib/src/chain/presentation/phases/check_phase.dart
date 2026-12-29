import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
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
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

// quality-ignore: cohesion — CheckPhase must expose the Phase overrides order, appliesTo, isDone and run as instance members
// quality-ignore: dependency-fan-out — CheckPhase wires the gate runner, ladder, committer and dispute collaborators of one check

const List<String> _humanOnlyCheck = <String>[
  'outside_packages',
  'undeclared_images',
  'lost_cases',
  'outside_tests',
  'weakened_tests',
  'pubspec_edits',
];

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

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final String key = '${s.id}/check';
    final List<String> gate = GateCall.check(
      topic,
      s.id,
      config: selfHosting ? p.posix.join(paths.binDir, 'config.yaml') : null,
    ).toArgs();
    final InProgress? record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: support.clock,
    );
    GateOutcome? g;
    if (record == null || record.key != key || record.role == 'gate') {
      support.markGatePhase(key);
      g = await gateRunner.runGate(gate, key: key);
      final Halt? halt = _haltFor(s, g);
      if (halt != null) {
        throw halt;
      }
    }
    if (g == null || !g.ok) {
      s = await _fixUntilGreen(s, key, gate, g);
    }
    await committer.commitPhase(
      subject: s.commit,
      body: 'Step ${s.id}: ${s.title}',
      trailers: trailersFor('done', step: s.id),
      scope: CommitScope(allowed: inStep(ws, s)),
    );
    await reporter.syncGitHub('running');
  }

  TrailerCommit? _lastRedCommit(Step s) => commits
      .where(
        (TrailerCommit c) =>
            c.step == s.id && (c.phase == 'red' || c.phase == 'red-fix'),
      )
      .lastOrNull;

  Future<Step> _fixUntilGreen(
    Step s,
    String key,
    List<String> gate,
    GateOutcome? g,
  ) async {
    final TrailerCommit? red = _lastRedCommit(s);
    int? startRung;
    String? ruling;
    bool first = false;
    int fixRung;
    while (true) {
      final StepBrief ctx = stepContext(
        ws,
        plan,
        s,
        role('fixer'),
        budgets: budgets,
      );
      final LadderResult r = await ladder.climb(
        key: key,
        role: role('fixer'),
        inlined: ctx.inlined,
        gate: gate,
        phase: 'fix',
        step: s.id,
        prior: <GateOutcome>[?g],
        packages: dirsOf(ws, s).join(' '),
        brief: (int rung, List<GateOutcome> failures, String? notes) =>
            sections(<(String, String)>[
              (
                '',
                'You are the **fixer** for the check of step ${s.id} of '
                    '**$topic**.',
              ),
              ('Your task', _fixerTask(red)),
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
        haltIf: (GateOutcome o) => _haltFor(s, o),
      );
      if (r.dispute == null) {
        fixRung = r.rung;
        break;
      }
      ruling = await disputes.settle(s, r, phase: 'check', gate: gate);
      first = ruling == null;
      startRung = r.rung < 1 ? null : r.rung;
      s = chain.steps.firstWhere((Step x) => x.id == s.id, orElse: () => s);
    }
    await committer.commitPhase(
      subject: 'fix${scopeOf(s)}: ${s.id} check',
      trailers: trailersFor('check-fix', step: s.id, rung: fixRung),
      scope: CommitScope(allowed: inStep(ws, s)),
    );
    return s;
  }
}

Halt? _haltFor(Step s, GateOutcome g) {
  final List<String> humanOnly = <String>[
    for (final String k in _humanOnlyCheck)
      if ((g.json[k] as List<Object?>?)?.isNotEmpty ?? false) k,
  ];
  if (!g.broken && humanOnly.isEmpty) {
    return null;
  }
  return Halt(
    '${s.id} check',
    g.summary,
    details: fenced(g.feedback, 'json'),
    step: s.id,
  );
}

String _fixerTask(TrailerCommit? red) {
  return <String>[
    "The step's check gate is red. Fix exactly what it reports, inside the step's packages:",
    "- `forbidden`: rewrite the added lines so no `forbid:` or `forbid_global:` pattern matches, keeping the behaviour. Each pattern is a **Don't** of the step or of the project, with its reason.",
    if (red != null)
      '- `missing_cases` / `test_drift`: the tests changed after the '
          'red commit `${red.sha}`. Restore those test files from it '
          '(`git show ${red.sha}:<path>`) and make the code pass '
          'them. Never change a test to fit the code.'
    else
      '- `missing_cases`: add each listed case, named exactly as planned, as one plain string literal.',
    '- `failing_cases` (a `tdd: refactor` step): a test the refactor could have broken fails. Make the code pass it; never change an assertion.',
    "- `outside_files`: a hand-written file the step's `files:` does not list changed. Undo that change, unless the step's **Do** forces it: then return `test_dispute` naming the file and the **Do** bullet.",
    '- `postconditions`: a `deletes:`, `moves:` or `exports:` of the step does not hold. Delete, move or export exactly what it names.',
    "- `stub_drift`: a declaration `stubs:` names changed its header since the red commit. Restore the red header, unless the step's **Do** forces the change: then return `test_dispute` naming the symbol and the **Do** bullet.",
    "Never delete a test, weaken an assertion or add `// ignore:`. Keep the step's tests passing.",
  ].join('\n');
}
