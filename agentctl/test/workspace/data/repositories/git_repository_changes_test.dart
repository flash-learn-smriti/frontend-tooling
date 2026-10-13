import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';

void main() {
  late Fixture f;
  late GitRepository git;

  setUp(() async {
    f = await Fixture.create();
    git = GitRepository(f.ws, InfraRetry());
  });
  tearDown(() => f.dispose());

  T right<T>(Either<Failure, T> e) =>
      e.getOrElse((l) => fail('expected Right, got Left: ${l.message}'));

  Future<void> commitAll(String message) async {
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', message]);
  }

  test('changesSince lists working-tree changes and untracked files against '
      'a revision (A4)', () async {
    f.write('keep.txt', 'one\ntwo\nthree\nfour\n');
    f.write('gone.txt', 'bye\n');
    f.write('old name.txt', 'rename me\nrename me\nrename me\n');
    await commitAll('files');

    f.write('keep.txt', 'changed\n');
    f.write('added.txt', 'new\n');
    await f.git(['add', 'added.txt']);
    await f.git(['rm', '-q', 'gone.txt']);
    await f.git(['mv', 'old name.txt', 'new name.txt']);
    f.write('untracked.txt', 'u\n');

    final changes = right(await git.changesSince('HEAD'));
    expect(
      changes.map((c) => c.toString()),
      unorderedEquals([
        'M keep.txt',
        'A added.txt',
        'D gone.txt',
        'D old name.txt',
        'A new name.txt',
        'A untracked.txt',
      ]),
    );
    expect(right(await git.uncommitted()), unorderedEquals(changes));
  });

  test('changesSince leaves out gate-ignored paths', () async {
    f.write('.agent/runs/report.json', '{}');
    f.write('pkg/coverage/lcov.info', 'x');
    f.write('real.txt', 'x');
    final changes = right(await git.changesSince('HEAD'));
    expect(changes.map((c) => c.path), ['real.txt']);
  });

  test("changesIn lists a commit's changes against its first parent and none "
      'for a merge', () async {
    f.write('a.txt', 'a');
    f.write('b.txt', 'b');
    await commitAll('add');
    f.write('a.txt', 'a2');
    await f.git(['rm', '-q', 'b.txt']);
    f.write('c.txt', 'c');
    await commitAll('mixed');
    final mixed = await f.git(['rev-parse', 'HEAD']);
    expect(
      right(await git.changesIn(mixed)).map((c) => c.toString()),
      unorderedEquals(['M a.txt', 'D b.txt', 'A c.txt']),
    );

    final trunk = await f.git(['rev-parse', '--abbrev-ref', 'HEAD']);
    await f.git(['checkout', '-q', '-b', 'side']);
    f.write('side.txt', 's');
    await commitAll('side');
    await f.git(['checkout', '-q', trunk]);
    f.write('main.txt', 'm');
    await commitAll('main');
    await f.git(['merge', '-q', '--no-ff', '-m', 'merge', 'side']);
    final merge = await f.git(['rev-parse', 'HEAD']);
    expect(right(await git.changesIn(merge)), isEmpty);
  });

  test('trackedChanges and untracked split the uncommitted paths', () async {
    f.write('tracked.txt', 'one\n');
    await commitAll('tracked');
    f.write('tracked.txt', 'two\n');
    f.write('fresh.txt', 'new\n');

    expect(right(await git.trackedChanges()), [
      const Change('M', 'tracked.txt'),
    ]);
    expect(right(await git.untracked()), [const Change('A', 'fresh.txt')]);
  });

  test('addedLines returns lines added since a revision, untracked files '
      'included, generated files skipped', () async {
    f.write('a.txt', 'keep\n');
    await commitAll('base');
    f.write('a.txt', 'keep\nadded one\nadded two\n');
    f.write('gen.g.dart', 'generated\n');
    await f.git(['add', 'gen.g.dart']);
    f.write('fresh.txt', 'untracked line\n');
    f.write('fresh.freezed.dart', 'untracked generated\n');

    final lines = right(await git.addedLines('HEAD'));
    expect(lines, contains('added one'));
    expect(lines, contains('added two'));
    expect(lines, contains('untracked line'));
    expect(lines, isNot(contains('keep')));
    expect(lines, isNot(contains('generated')));
    expect(lines, isNot(contains('untracked generated')));
  });

  test(
    'addedLines keeps only files under dirs and accepted by where',
    () async {
      f.write('pkg/a.txt', 'base\n');
      f.write('other/b.txt', 'base\n');
      await commitAll('base');
      f.write('pkg/a.txt', 'base\npkg line\n');
      f.write('pkg/skip.md', 'md line\n');
      f.write('other/b.txt', 'base\nother line\n');
      f.write('other/new.txt', 'other untracked\n');
      f.write('pkg/new.txt', 'pkg untracked\n');

      final scoped = right(await git.addedLines('HEAD', dirs: ['pkg']));
      expect(scoped, unorderedEquals(['pkg line', 'md line', 'pkg untracked']));

      final filtered = right(
        await git.addedLines(
          'HEAD',
          dirs: ['pkg'],
          where: (p) => p.endsWith('.txt'),
        ),
      );
      expect(filtered, unorderedEquals(['pkg line', 'pkg untracked']));
    },
  );
}
