import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../support/mocks.dart';
import '../../support/run_unit.dart';

void main() {
  test('a generated env.g.dart is no longer kept out of commits', () {
    expect(neverStaged('packages/core/lib/src/config/env/env.g.dart'), isFalse);
  });

  test('a commit with a change outside its scope and no step trailer halts at '
      'its phase with no step (A17)', () async {
    final RunUnit u = RunUnit();
    final MockGitRepositoryInterface git = MockGitRepositoryInterface();
    when(git.uncommitted).thenAnswer(
      (_) async => const Right<Failure, List<Change>>(<Change>[
        Change('A', 'packages/demo/lib/stray.dart'),
      ]),
    );
    when(
      git.untracked,
    ).thenAnswer((_) async => const Right<Failure, List<Change>>(<Change>[]));
    final Repo repo = Repo(
      u.ws,
      environment: const <String, String>{},
      git: git,
    );

    final Halt? halt = await repo
        .commit(
          subject: 'review',
          trailers: <String, String>{'Phase': 'review', 'Step': ''},
          scope: CommitScope(allowed: (_) => false),
        )
        .then<Halt?>((_) => null)
        .onError<Halt>((Halt e, _) => e);

    expect(halt, isNotNull);
    expect(halt!.where, 'review');
    expect(halt.step, '');
    expect(halt.reason, contains('A packages/demo/lib/stray.dart'));
  });
}
