import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart'
    show displayHalt;
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: cohesion — MutationPhase must expose the Phase overrides order, appliesTo, isDone and run as instance members
// quality-ignore: dependency-fan-out — MutationPhase wires the mutation scan, ladder, ledger, notes and committer together

class MutationScan {
  const MutationScan({
    required this.tried,
    required this.survivors,
    required this.seconds,
    this.dropped = 0,
  });

  final int tried;
  final int dropped;
  final List<MutationHunk> survivors;
  final int seconds;
}

abstract interface class MutationSurvivors {
  Future<MutationScan> survivors(Step s, {required int cap});
}

abstract interface class ReviewerNotes {
  void add(String step, String note);
}

@LazySingleton(as: Phase, scope: 'run')
class MutationPhase with RunAccess implements Phase {
  MutationPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.ledger,
    required this.ladder,
    required this.committer,
    required this.survivors,
    required this.notes,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Ledger ledger;
  final Ladder ladder;
  final Committer committer;
  final MutationSurvivors survivors;
  final ReviewerNotes notes;

  @override
  int get order => 25;

  @override
  bool appliesTo(Step s) => hasRed(s) && has('green', step: s.id);

  @override
  bool isDone(Step s) => ledger.rows().whereType<MutationRow>().any(
    (MutationRow r) => r.key == '${s.id}/mutation',
  );

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final MutationScan scan = await survivors.survivors(
      s,
      cap: budgets.mutationHunksPerStep,
    );
    final List<MutationHunk> found = scan.survivors;
    final List<String> collected = <String>[];
    void note(String text) {
      notes.add(s.id, text);
      collected.add('[${s.id}] $text');
    }

    if (scan.dropped > 0) {
      note(
        '${scan.dropped} hunks were skipped and never tested: over the mutation '
        'cap of ${budgets.mutationHunksPerStep} per step, or not revertable.',
      );
    }
    bool fixed = false;
    for (int i = 0; i < found.length; i++) {
      if (await _climb(s, found[i], i, note)) {
        fixed = true;
      }
    }
    if (fixed) {
      for (final MutationHunk h in (await survivors.survivors(
        s,
        cap: budgets.mutationHunksPerStep,
      )).survivors) {
        note(_note(h, 'still survives after the red-fix'));
      }
    }
    ledger.record(
      LedgerRow.mutation(
        key: '${s.id}/mutation',
        hunksTried: scan.tried,
        survivors: found.length,
        seconds: scan.seconds,
        skipped: scan.dropped,
        notes: collected,
      ),
    );
  }

  Future<bool> _climb(
    Step s,
    MutationHunk hunk,
    int index,
    void Function(String) note,
  ) async {
    final String text = _hunkText(hunk);
    final LadderResult r = await ladder.climb(
      key: '${s.id}/mutation/$index',
      role: role('test-writer'),
      gate: GateCall.red(topic, s.id, fix: true).toArgs(),
      phase: 'red-fix',
      step: s.id,
      haltIf: (GateOutcome g) => displayHalt('${s.id}/mutation', s.id, g),
      packages: _packageDir(hunk),
      brief: (int rung, List<GateOutcome> failures, String? prior) =>
          sections(<(String, String)>[
            (
              '',
              'You are the **test-writer** for step ${s.id} of **$topic**. '
                  'Reverting the hunk below leaves every test green, so no '
                  'test pins it.',
            ),
            (
              'Your task',
              'Add or strengthen an assertion in the step tests so they fail '
                  'with this hunk reverted and pass with it applied. If the '
                  'hunk cannot be tested through the public API, dispute with '
                  'the reason instead. Change only test files.',
            ),
            ('Untested hunk', text),
            (
              'Ground rules',
              groundRules(
                worktree: ws.root,
                writes: true,
                selfCheck: 'red $topic ${s.id} --fix',
              ),
            ),
            ('Previous attempts', failuresSection(failures)),
          ]),
    );
    final AgentOutcome? outcome = r.dispute;
    if (outcome != null) {
      final Map<Object?, Object?>? d =
          outcome.structured?['dispute'] as Map<Object?, Object?>?;
      final String claim = '${d?['claim'] ?? outcome.text}';
      note(_note(hunk, claim));
      return false;
    }
    if (r.testFailure != null) {
      note(_note(hunk, 'the red-fix left the tests failing'));
      return false;
    }
    await committer.commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} pin an untested hunk',
      trailers: trailersFor('red-fix', step: s.id, rung: r.rung),
      scope: CommitScope(
        allowed: (String path) => path.startsWith('${_packageDir(hunk)}/'),
        include: (Change c) => c.isTest,
      ),
    );
    return true;
  }
}

String _packageDir(MutationHunk h) => h.file.split('/').take(2).join('/');

String _note(MutationHunk h, String reason) =>
    'Untested hunk in ${h.file} ${h.header}: $reason\n\n${_hunkText(h)}';

String _hunkText(MutationHunk h) => <String>[
  '${h.file} ${h.header}',
  ...h.removed.map((String l) => '-$l'),
  ...h.added.map((String l) => '+$l'),
].join('\n');
