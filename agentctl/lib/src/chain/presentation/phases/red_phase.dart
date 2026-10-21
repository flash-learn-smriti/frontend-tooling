import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/orchestrator/roles.dart' show role;
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:injectable/injectable.dart';

/// The red phase: a test-writer pins the step's tests before any code.
@LazySingleton(as: Phase, scope: 'run')
class RedPhase with RunAccess implements Phase {
  RedPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.ladder,
    required this.committer,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Ladder ladder;
  final Committer committer;

  @override
  int get order => 10;

  @override
  bool appliesTo(Step s) => hasRed(s);

  @override
  bool isDone(Step s) => has('red', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final characterize = s.tdd == 'characterize';
    final ctx = stepContext(ws, plan, s, role('test-writer'), budgets: budgets);
    final r = await ladder.climb(
      key: '${s.id}/red',
      role: role('test-writer'),
      inlined: ctx.inlined,
      gate: GateCall.red(topic, s.id).toArgs(),
      phase: 'red',
      step: s.id,
      gateFirst: gateFirst,
      packages: dirsOf(ws, s).join(' '),
      haltIf: characterize ? (g) => _characterizeHalt(s, g) : null,
      brief: (rung, failures, notes) => sections([
        (
          '',
          'You are the **test-writer** for step ${s.id} (red phase) of '
              '**$topic**, chain $tag.',
        ),
        (
          'Your task',
          characterize
              ? 'Write exactly the test cases the step lists, in the files it '
                    'names. They pin behaviour the code already has: write no '
                    'stubs and change no `lib/` file. Apply the step\'s '
                    '`pubspec.yaml` bullets (a dev dependency the tests need, '
                    'the version bump). A failing case is a **finding**: '
                    'don\'t change its generator, assertion or name to make it '
                    'pass — finish `done` and list it in `notes`.'
              : 'Write exactly the test cases the step lists, in the '
                    'files it names, plus the stubs in `stubs:` throwing '
                    "`UnimplementedError('tdd-stub')`, so the tests compile and "
                    'fail for the right reason. Never implement behaviour. '
                    'Apply the step\'s `pubspec.yaml` bullets (a dev dependency '
                    'the tests need, the version bump).',
        ),
        (
          'Ground rules',
          groundRules(
            worktree: ws.root,
            writes: true,
            selfCheck: characterize ? null : 'red $topic ${s.id}',
          ),
        ),
        ('', ctx.text),
        ('Previous attempts', failuresSection(failures)),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]),
    );
    await committer.commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} pin ${lowerFirst(s.title)}',
      trailers: trailersFor('red', step: s.id, rung: r.rung),
      scope: CommitScope(allowed: inStep(ws, s), allowDeletes: false),
    );
  }

  /// A characterize case that fails is a found bug, not something to retry.
  Halt? _characterizeHalt(Step s, GateOutcome g) {
    final failing = g.json['characterize_failing'];
    if (failing is! List || failing.isEmpty) return null;
    return Halt(
      '${s.id}/red',
      g.summary,
      details: [
        fenced(g.feedback, 'json'),
        if (g.report != null) 'Full report: `${g.report}`',
      ].join('\n\n'),
      step: s.id,
    );
  }
}
