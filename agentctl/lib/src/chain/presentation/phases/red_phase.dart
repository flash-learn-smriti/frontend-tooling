import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/phases/gate_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/red_probe.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — RedPhase sequences ladder, committer, dispute and probe collaborators

Halt? displayHalt(String where, String step, GateOutcome g) {
  final Object? missing = g.json['display_unavailable'];
  if (missing is! List || missing.isEmpty) {
    return null;
  }
  return Halt(
    where,
    g.summary,
    details: <String>[
      fenced(g.feedback, 'json'),
      'Run `mise run doctor`.',
    ].join('\n\n'),
    step: step,
  );
}

@LazySingleton(as: Phase, scope: 'run')
class RedPhase with RunAccess implements Phase {
  RedPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.ladder,
    required this.committer,
    required this.disputes,
    required this.probe,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Ladder ladder;
  final Committer committer;
  final GateDisputes disputes;
  final RedProbe probe;

  @override
  int get order => 10;

  @override
  bool appliesTo(Step s) => hasRed(s);

  @override
  bool isDone(Step s) => has('red', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final List<String> gate = GateCall.red(topic, s.id).toArgs();
    String? ruling;
    int? startRung;
    bool first = gateFirst;
    final List<GateOutcome> probeFailures = <GateOutcome>[];
    while (true) {
      final bool characterize = s.tdd == 'characterize';
      final StepBrief ctx = stepContext(
        ws,
        plan,
        s,
        role('test-writer'),
        budgets: budgets,
      );
      final Step step = s;
      final String? given = ruling;
      final LadderResult r = await ladder.climb(
        key: '${s.id}/red',
        role: role('test-writer'),
        inlined: ctx.inlined,
        gate: gate,
        arbitrated: true,
        phase: 'red',
        step: s.id,
        gateFirst: first,
        startRung: startRung,
        prior: List<GateOutcome>.of(probeFailures),
        packages: dirsOf(ws, s).join(' '),
        haltIf: (GateOutcome g) =>
            displayHalt('${step.id}/red', step.id, g) ??
            (characterize ? _characterizeHalt(step, g) : null),
        brief: (int rung, List<GateOutcome> failures, String? notes) => sections(<
          (String, String)
        >[
          (
            '',
            'You are the **test-writer** for step ${step.id} (${step.title}, red phase) of '
                '**$topic**, chain $tag.',
          ),
          (
            'Your task',
            '${characterize ? 'Write exactly the test cases the step lists, in the files it '
                          'names. They pin behaviour the code already has: write no '
                          'stubs and change no `lib/` file. A failing case is a **finding**: '
                          "don't change its generator, assertion or name to make it "
                          'pass — finish `done` and list it in `notes`.' : 'Write exactly the test cases the step lists, in the '
                          'files it names, plus the stubs in `stubs:` throwing '
                          "`UnimplementedError('tdd-stub')`, so the tests compile and "
                          'fail for the right reason. Never implement behaviour.'} '
                'Each file in "Existing tests this step affects" is edited to match the '
                'step, or its reason for staying as it is goes in `notes`.',
          ),
          (
            'Ground rules',
            groundRules(
              worktree: ws.root,
              writes: true,
              selfCheck: characterize ? null : 'red $topic ${step.id}',
            ),
          ),
          ('Arbiter ruling on your gate dispute', given ?? ''),
          ('', ctx.text),
          ('Previous attempts', failuresSection(failures)),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      if (r.passed) {
        final List<Map<String, String>> wrong = characterize
            ? const <Map<String, String>>[]
            : await probe.run(s);
        if (wrong.isEmpty) {
          await committer.commitPhase(
            subject: 'test${scopeOf(s)}: ${s.id} pin ${lowerFirst(s.title)}',
            trailers: trailersFor('red', step: s.id, rung: r.rung),
            scope: CommitScope(allowed: inStep(ws, s), allowDeletes: false),
          );
          return;
        }
        probeFailures.add(
          GateOutcome(1, <String, Object?>{
            'summary':
                '${wrong.length} case(s) fail on test setup, not on the behaviour',
            'wrong_reason': wrong,
          }, ''),
        );
        first = false;
        startRung = r.rung < 1 ? null : r.rung;
        s = chain.steps.firstWhere((Step x) => x.id == s.id, orElse: () => s);
        continue;
      }
      ruling = await disputes.settle(s, r, phase: 'red', gate: gate);
      first = ruling == null;
      startRung = r.rung < 1 ? null : r.rung;
      s = chain.steps.firstWhere((Step x) => x.id == s.id, orElse: () => s);
    }
  }
}

Halt? _characterizeHalt(Step s, GateOutcome g) {
  final Object? failing = g.json['characterize_failing'];
  if (failing is! List || failing.isEmpty) {
    return null;
  }
  return Halt(
    '${s.id}/red',
    g.summary,
    details: <String>[
      fenced(g.feedback, 'json'),
      if (g.report != null) 'Full report: `${g.report}`',
    ].join('\n\n'),
    step: s.id,
  );
}
