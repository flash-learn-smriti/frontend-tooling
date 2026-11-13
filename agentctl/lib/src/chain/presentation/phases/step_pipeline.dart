import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';

/// Runs one step through its phases, in `order`, skipping the ones that don't
/// apply or are done.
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
    if (has('done', step: s.id)) return;
    log('▶ ${s.id}  ${s.title}');
    final last = lastFor(s.id)?.phase;
    var human = last == 'human' || last == 'amend';
    for (final phase in phases) {
      final fresh = chain.steps.firstWhere(
        (x) => x.id == s.id,
        orElse: () => s,
      );
      if (!phase.appliesTo(fresh) || phase.isDone(fresh)) continue;
      await phase.run(fresh, gateFirst: human);
      human = false;
    }
  }
}
