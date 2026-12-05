import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';

class StepPipeline with RunAccess {
  StepPipeline({
    required this.ctx,
    required this.store,
    required List<Phase> phases,
  }) : phases = List<Phase>.unmodifiable(
         phases.toList()
           ..sort((Phase a, Phase b) => a.order.compareTo(b.order)),
       );

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final List<Phase> phases;

  Future<void> run(Step s) async {
    if (has('done', step: s.id)) {
      return;
    }
    log('▶ ${s.id}  ${s.title}');
    final String? last = lastFor(s.id)?.phase;
    bool human = last == 'human' || last == 'amend';
    for (final Phase phase in phases) {
      final Step fresh = chain.steps.firstWhere(
        (Step x) => x.id == s.id,
        orElse: () => s,
      );
      if (!phase.appliesTo(fresh) || phase.isDone(fresh)) {
        continue;
      }
      await phase.run(fresh, gateFirst: human);
      human = false;
    }
  }
}
