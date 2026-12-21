import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../support/mocks.dart';
import '../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockGitRepositoryInterface git;
  late MockRepo repo;

  void answer(String args, String stdout) =>
      when(
        () => git.run(
          any(
            that: predicate<List<String>>(
              (List<String> a) => a.join(' ') == args,
            ),
          ),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, ProcResult>(ProcResult(0, stdout, '')),
      );

  void gitSays({required String diff}) {
    answer('status --porcelain=v1 -z -uall', ' M a.dart\x00');
    answer('diff HEAD --binary', diff);
    answer('ls-files --others --exclude-standard -z', '');
  }

  Future<HaltState> read() => HaltState.read(
    u.ws,
    repo,
    Chain(1, 'docs/specs/topic/chains/01-first', <Step>[]),
    '01-01/green',
  );

  setUp(() {
    u = RunUnit();
    git = MockGitRepositoryInterface();
    repo = MockRepo();
    when(() => repo.gitRepository).thenReturn(git);
    when(() => git.head())
        .thenAnswer((_) async => const Right<Failure, String>('abc123'));
  });

  test("HaltState.read's tree changes when the uncommitted diff changes "
      '(A17)', () async {
    gitSays(diff: '+one');
    final HaltState first = await read();
    final HaltState again = await read();

    gitSays(diff: '+one\n+two');
    final HaltState edited = await read();

    expect(again.tree, first.tree);
    expect(edited.tree, isNot(first.tree));
    expect(edited.head, first.head);
  });
}
