import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — SnapPhase wires workspace, support, commit and gate collaborators together

@LazySingleton(as: Phase, scope: 'run')
class SnapPhase with RunAccess implements Phase {
  SnapPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.support,
    required this.committer,
    required this.gateRunner,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final RunSupport support;
  final Committer committer;
  final GateRunner gateRunner;

  @override
  int get order => 30;

  @override
  bool appliesTo(Step s) => s.goldens.isNotEmpty;

  @override
  bool isDone(Step s) => has('snap', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    support.markGatePhase('${s.id}/snap');
    final GateOutcome g = await gateRunner.runGate(
      GateCall.snap(topic, s.id).toArgs(),
    );
    if (!g.ok) {
      throw Halt(
        '${s.id} snap',
        g.summary,
        details: fenced(g.feedback, 'json'),
        step: s.id,
      );
    }
    await committer.commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} goldens',
      trailers: trailersFor('snap', step: s.id),
      scope: CommitScope(allowed: inStep(ws, s)),
    );
  }
}
