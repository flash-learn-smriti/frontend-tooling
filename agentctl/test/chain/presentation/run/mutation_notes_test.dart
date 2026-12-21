import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/run/mutation_notes.dart';
import 'package:test/test.dart';

void main() {
  late RunStateStore store;

  setUp(() {
    store = RunStateStore(const RunState(baseRef: 'b', prBase: 'p'));
  });

  test('a new run state carries no mutation notes', () {
    expect(store.value.mutationNotes, isEmpty);
  });

  test('a note added for a step lands verbatim in the run state', () {
    MutationNotes(store).add('01-01', 'Untested hunk in a.dart: no seam');

    expect(
      store.value.mutationNotes.where(
        (String n) => n.contains('Untested hunk in a.dart: no seam'),
      ),
      hasLength(1),
    );
  });

  test('notes accumulate in insertion order and survive other updates', () {
    MutationNotes(store)
      ..add('01-01', 'first note')
      ..add('01-02', 'second note');
    store.update((RunState s) => s.copyWith(currentKey: 'k'));

    final List<String> all = store.value.mutationNotes;
    expect(all, hasLength(2));
    expect(all[0], contains('first note'));
    expect(all[1], contains('second note'));
  });

  test('a second MutationNotes over the same store sees earlier notes', () {
    MutationNotes(store).add('01-01', 'kept note');
    MutationNotes(store).add('01-01', 'later note');

    expect(store.value.mutationNotes, hasLength(2));
    expect(store.value.mutationNotes.first, contains('kept note'));
  });

  test('notes survive a RunState copy into a fresh store', () {
    MutationNotes(store)
      ..add('01-01', 'persisted one')
      ..add('01-02', 'persisted two');

    final RunStateStore restarted = RunStateStore(
      store.value.copyWith(currentKey: 'other'),
    );

    expect(restarted.value.mutationNotes, hasLength(2));
    expect(restarted.value.mutationNotes[0], contains('persisted one'));
    expect(restarted.value.mutationNotes[1], contains('persisted two'));
  });

  test('a RunState built with explicit notes keeps them', () {
    const RunState s = RunState(
      baseRef: 'b',
      prBase: 'p',
      mutationNotes: <String>['x', 'y'],
    );

    expect(s.mutationNotes, <String>['x', 'y']);
    expect(s.copyWith(baseRef: 'c').mutationNotes, <String>['x', 'y']);
  });

  test('a note names the step it was added for', () {
    MutationNotes(store).add('02-03', 'body text');

    expect(store.value.mutationNotes.single, contains('02-03'));
  });
}
