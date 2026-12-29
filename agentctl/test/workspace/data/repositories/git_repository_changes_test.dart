import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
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

  test('changesSince lists working-tree changes and untracked files against '
      'a revision (A4)', () async {
    f
      ..write('keep.txt', 'one\ntwo\nthree\nfour\n')
      ..write('gone.txt', 'bye\n')
      ..write('old name.txt', 'rename me\nrename me\nrename me\n');
    await commitAll('files');

    f
      ..write('keep.txt', 'changed\n')
      ..write('added.txt', 'new\n');
    await f.git(<String>['add', 'added.txt']);
    await f.git(<String>['rm', '-q', 'gone.txt']);
    await f.git(<String>['mv', 'old name.txt', 'new name.txt']);
    f.write('untracked.txt', 'u\n');

    final List<Change> changes = right(await git.changesSince('HEAD'));
    expect(
      changes.map((Change c) => c.toString()),
      orderedEquals(<dynamic>[
        'A added.txt',
        'D gone.txt',
        'M keep.txt',
        'A new name.txt',
        'D old name.txt',
        'A untracked.txt',
      ]),
    );
    expect(right(await git.uncommitted()), orderedEquals(changes));
  });

  test('changesSince leaves out gate-ignored paths', () async {
    f
      ..write('.agent/runs/report.json', '{}')
      ..write('pkg/coverage/lcov.info', 'x')
      ..write('real.txt', 'x');
    final List<Change> changes = right(await git.changesSince('HEAD'));
    expect(changes.map((Change c) => c.path), <String>['real.txt']);
  });

  test("changesIn lists a commit's changes against its first parent and none "
      'for a merge', () async {
    f
      ..write('a.txt', 'a')
      ..write('b.txt', 'b');
    await commitAll('add');
    f.write('a.txt', 'a2');
    await f.git(<String>['rm', '-q', 'b.txt']);
    f.write('c.txt', 'c');
    await commitAll('mixed');
    final String mixed = await f.git(<String>['rev-parse', 'HEAD']);
    expect(
      right(await git.changesIn(mixed)).map((Change c) => c.toString()),
      orderedEquals(<dynamic>['M a.txt', 'D b.txt', 'A c.txt']),
    );

    final String trunk = await f.git(<String>[
      'rev-parse',
      '--abbrev-ref',
      'HEAD',
    ]);
    await f.git(<String>['checkout', '-q', '-b', 'side']);
    f.write('side.txt', 's');
    await commitAll('side');
    await f.git(<String>['checkout', '-q', trunk]);
    f.write('main.txt', 'm');
    await commitAll('main');
    await f.git(<String>['merge', '-q', '--no-ff', '-m', 'merge', 'side']);
    final String merge = await f.git(<String>['rev-parse', 'HEAD']);
    expect(right(await git.changesIn(merge)), isEmpty);
  });

  test('trackedChanges and untracked split the uncommitted paths', () async {
    f.write('tracked.txt', 'one\n');
    await commitAll('tracked');
    f
      ..write('tracked.txt', 'two\n')
      ..write('fresh.txt', 'new\n');

    expect(right(await git.trackedChanges()), <Change>[
      const Change('M', 'tracked.txt'),
    ]);
    expect(right(await git.untracked()), <Change>[
      const Change('A', 'fresh.txt'),
    ]);
  });

  test('addedLines returns lines added since a revision, untracked files '
      'included, generated files skipped', () async {
    f.write('a.txt', 'keep\n');
    await commitAll('base');
    f
      ..write('a.txt', 'keep\nadded one\nadded two\n')
      ..write('gen.g.dart', 'generated\n');
    await f.git(<String>['add', 'gen.g.dart']);
    f
      ..write('fresh.txt', 'untracked line\n')
      ..write('fresh.freezed.dart', 'untracked generated\n');

    final List<String> lines = right(await git.addedLines('HEAD'));
    expect(lines, contains('added one'));
    expect(lines, contains('added two'));
    expect(lines, contains('untracked line'));
    expect(lines, isNot(contains('keep')));
    expect(lines, isNot(contains('generated')));
    expect(lines, isNot(contains('untracked generated')));
  });

  test('addedLines keeps added lines that begin with "++" or "+++"', () async {
    f
      ..write('a.txt', 'keep\n')
      ..write('b.txt', 'keep\n');
    await commitAll('base');
    f
      ..write('a.txt', 'keep\n++i;\n++ x\n')
      ..write('b.txt', 'keep\n+++ b/fake\nafter\n');

    expect(
      right(await git.addedLines('HEAD')),
      orderedEquals(<dynamic>['++i;', '++ x', '+++ b/fake', 'after']),
    );
  });

  test(
    'addedLines keeps only files under dirs and accepted by where',
    () async {
      f
        ..write('pkg/a.txt', 'base\n')
        ..write('other/b.txt', 'base\n');
      await commitAll('base');
      f
        ..write('pkg/a.txt', 'base\npkg line\n')
        ..write('pkg/skip.md', 'md line\n')
        ..write('other/b.txt', 'base\nother line\n')
        ..write('other/new.txt', 'other untracked\n')
        ..write('pkg/new.txt', 'pkg untracked\n');

      final List<String> scoped = right(
        await git.addedLines('HEAD', dirs: <String>['pkg']),
      );
      expect(
        scoped,
        orderedEquals(<dynamic>['pkg line', 'pkg untracked', 'md line']),
      );

      final List<String> filtered = right(
        await git.addedLines(
          'HEAD',
          dirs: <String>['pkg'],
          where: (String p) => p.endsWith('.txt'),
        ),
      );
      expect(filtered, orderedEquals(<dynamic>['pkg line', 'pkg untracked']));
    },
  );

  group('showFile and listFiles', () {
    test("showFile answers a file's text at a revision, not the working "
        "tree's (A7)", () async {
      f.write('a.txt', 'hello\n');
      await commitAll('a');
      f.write('a.txt', 'changed\n');
      expect(right(await git.showFile('HEAD', 'a.txt')), 'hello\n');
    });

    test('showFile answers null for a path the revision lacks (A7)', () async {
      expect(right(await git.showFile('HEAD', 'missing.txt')), isNull);
    });

    Future<void> listingFixture() async {
      f
        ..write('.gitignore', '*.log\n')
        ..write('pkg/a.dart', 'a')
        ..write('other/d.dart', 'd');
      await commitAll('listing');
      f
        ..write('pkg/b c.dart', 'b')
        ..write('pkg/x.log', 'x');
    }

    test('listFiles lists tracked and untracked files under the paths, unquoted, skipping ignored (A8)', () async {
      await listingFixture();
      final List<String> files = right(await git.listFiles(<String>['pkg']));
      expect(files, orderedEquals(<dynamic>['pkg/b c.dart', 'pkg/a.dart']));
    });

    test('listFiles with no paths lists the whole tree (A8)', () async {
      await listingFixture();
      final List<String> files = right(await git.listFiles(<String>[]));
      const Set<String> fixtureFiles = <String>{
        '.gitignore',
        'other/d.dart',
        'pkg/a.dart',
        'pkg/b c.dart',
      };
      expect(
        files.where(fixtureFiles.contains),
        orderedEquals(<dynamic>[
          'pkg/b c.dart',
          '.gitignore',
          'other/d.dart',
          'pkg/a.dart',
        ]),
      );
      expect(files, isNot(contains('pkg/x.log')));
    });

    test('listFiles outside a repository is a gate failure starting git '
        'ls-files failed (A8)', () async {
      final Directory out = Directory.systemTemp.createTempSync(
        'agentctl_nogit_',
      );
      addTearDown(() => out.deleteSync(recursive: true));
      final GitRepository outside = GitRepository(
        Workspace(out.path, const IoShell(), files: const IoFileStore()),
        InfraRetry(clock: const SystemClock()),
      );
      final Failure? failure = (await outside.listFiles(<String>[]))
          .getLeft()
          .toNullable();
      expect(
        failure,
        isA<GateFailure>().having(
          (GateFailure f) => f.message,
          'message',
          startsWith('git ls-files failed: '),
        ),
      );
    });
  });
}
