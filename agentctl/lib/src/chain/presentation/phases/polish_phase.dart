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
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart' show GateOutcome;
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — PolishPhase wires the ladder, arbiter, gate runner and committer together

@LazySingleton(as: Phase, scope: 'run')
class PolishPhase with RunAccess implements Phase {
  PolishPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.ladder,
    required this.support,
    required this.committer,
    required this.gateRunner,
    required this.arbiter,
    required this.ledger,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Ladder ladder;
  final RunSupport support;
  final Committer committer;
  final GateRunner gateRunner;
  final Arbiter arbiter;
  final Ledger ledger;

  @override
  int get order => 40;

  @override
  bool appliesTo(Step s) => true;

  @override
  bool isDone(Step s) => has('polish', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    final String key = '${s.id}/polish';
    final InProgress? record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: support.clock,
    );
    final List<String> verify = GateCall.polish(
      topic,
      s.id,
      verify: true,
    ).toArgs();
    final GateOutcome v;
    if (record == null || record.key != key || record.role == 'gate') {
      support.markGatePhase(key);
      v = await gateRunner.runGate(
        GateCall.polish(topic, s.id, thenVerify: true).toArgs(),
        key: key,
      );
    } else {
      v = await gateRunner.runGate(verify, key: key);
    }
    int rung = 0;
    if (!v.ok) {
      final StepBrief ctx = stepContext(
        ws,
        plan,
        s,
        role('lint-fixer'),
        budgets: budgets,
      );
      final LadderResult r = await ladder.climb(
        key: key,
        role: role('lint-fixer'),
        inlined: ctx.inlined,
        gate: verify,
        phase: 'polish',
        step: s.id,
        prior: <GateOutcome>[v],
        settleDispute: (GateOutcome last) async {
          final Map<String, Object?> verdict = await arbiter.arbitrateGate(
            s,
            <String, Object?>{Ladder.disputeKey: last.json[Ladder.disputeKey]},
            phase: 'polish',
            gate: verify,
          );
          if (verdict['verdict'] != 'defer') {
            return null;
          }
          ledger.record(
            LedgerRow.deferred(
              stage: 'polish',
              id: s.id,
              reason: '${verdict['reason'] ?? ''}',
              rule: '${verdict['rule'] ?? ''}',
              file: '${verdict['file'] ?? ''}',
            ),
          );
          return const LadderResult(rung: 0);
        },
        packages: dirsOf(ws, s).join(' '),
        brief: (int rung, List<GateOutcome> failures, String? notes) => sections(
          <(String, String)>[
            ('', 'You are the **lint-fixer** for step ${s.id} of **$topic**.'),
            (
              'Your task',
              '`dart format` and `dart fix` already ran. Clear the '
                  'analyzer diagnostics, import-boundary violations and custom '
                  'lint violations (`smriti/*`, each naming its guide) below '
                  'without changing behaviour or what any test asserts. Never add '
                  '`// '
                  'ignore:`.',
            ),
            (
              'Ground rules',
              groundRules(
                worktree: ws.root,
                writes: true,
                selfCheck: 'polish $topic ${s.id} --verify',
              ),
            ),
            ('What the gate reports', failuresSection(failures)),
            ('', ctx.text),
            ('Diagnosis of earlier failures', notes ?? ''),
          ],
        ),
      );
      rung = r.rung;
    }
    await committer.commitPhase(
      subject: 'style${scopeOf(s)}: ${s.id} polish',
      trailers: trailersFor('polish', step: s.id, rung: rung),
      scope: CommitScope(allowed: inStep(ws, s)),
    );
  }
}
