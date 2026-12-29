import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';

void main() {
  late Fixture f;
  late GitRepository git;

  setUp(() async {
    f = await Fixture.create();
    git = GitRepository(f.ws, InfraRetry(clock: const SystemClock()));
  });
  tearDown(() => f.dispose());

  T right<T>(Either<Failure, T> e) => e.getOrElse(
    (Failure l) => fail('expected Right, got Left: ${l.message}'),
  );

  Future<void> commitAll(String message) async {
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', message]);
  }

  group('addedLines', () {
    test('leaves out gate-ignored untracked files', () async {
      f.write('base.txt', 'base\n');
      await commitAll('base');
      f
        ..write('.agent/runs/report.json', 'ignored\n')
        ..write('real.txt', 'kept\n');

      expect(right(await git.addedLines('HEAD')), <String>['kept']);
    });

    test('keeps the last untracked line of a file without a trailing '
        'newline, and one blank line for a double trailing newline', () async {
      f.write('base.txt', 'base\n');
      await commitAll('base');
      f
        ..write('x.txt', 'alpha\nbeta')
        ..write('y.txt', 'gamma\n\n');

      expect(
        right(await git.addedLines('HEAD')),
        orderedEquals(<String>['alpha', 'beta', 'gamma', '']),
      );
    });

    test(
      'lists tracked diff lines in path order, then untracked lines',
      () async {
        f
          ..write('zed.txt', 'z\n')
          ..write('alpha.txt', 'a\n');
        await commitAll('base');
        f
          ..write('zed.txt', 'z\nzed-line\n')
          ..write('alpha.txt', 'a\nalpha-line\n')
          ..write('mid.txt', 'mid-line\n');

        expect(
          right(await git.addedLines('HEAD')),
          orderedEquals(<String>['alpha-line', 'zed-line', 'mid-line']),
        );
      },
    );

    test(
      'ignores removed lines, hunk headers and the no-newline marker',
      () async {
        f.write('r.txt', 'old\n');
        await commitAll('base');
        f.write('r.txt', 'new');

        expect(right(await git.addedLines('HEAD')), <String>['new']);
      },
    );

    test('keeps an added line whose text starts with a plus sign', () async {
      f.write('p.txt', 'base\n');
      await commitAll('base');
      f.write('p.txt', 'base\n+plus\n');

      expect(right(await git.addedLines('HEAD')), <String>['+plus']);
    });

    test(
      'returns nothing for a tracked file deleted since the revision',
      () async {
        f.write('d.txt', 'gone\n');
        await commitAll('base');
        await f.git(<String>['rm', '-q', 'd.txt']);

        expect(right(await git.addedLines('HEAD')), isEmpty);
      },
    );

    test(
      'is a gate failure starting git diff failed for an unknown revision',
      () async {
        f.write('base.txt', 'base\n');
        await commitAll('base');

        final Failure? failure = (await git.addedLines('no-such-rev'))
            .getLeft()
            .toNullable();
        expect(
          failure,
          isA<GateFailure>().having(
            (GateFailure g) => g.message,
            'message',
            startsWith('git diff --no-renames '),
          ),
        );
      },
    );
  });
}
