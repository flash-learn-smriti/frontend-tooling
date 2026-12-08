import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/phases/mutation_phase.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: ReviewerNotes, scope: 'run')
class MutationNotes implements ReviewerNotes {
  MutationNotes(this.store);

  final RunStateStore store;

  @override
  void add(String step, String note) => store.update(
    (RunState s) => s.copyWith(
      mutationNotes: <String>[...s.mutationNotes, '[$step] $note'],
    ),
  );
}
