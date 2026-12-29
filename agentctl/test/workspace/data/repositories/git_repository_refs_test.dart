import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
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

  test("out returns git's trimmed stdout (A4)", () async {
    final Either<Failure, String> r = await git.out(<String>[
      'log',
      '-1',
      '--format=%s',
    ]);
    expect(right(r), 'init');
  });

  test("out returns Failure.gate 'git <args> failed: <stderr>' when git "
      'fails (A4)', () async {
    final Either<Failure, String> r = await git.out(<String>[
      'rev-parse',
      '--verify',
      'no-such-ref',
    ]);
    final Failure? failure = r.getLeft().toNullable();
    const String prefix = 'git rev-parse --verify no-such-ref failed: ';
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure x) => x.text,
        'text',
        startsWith(prefix),
      ),
    );
    final String text = (failure! as GateFailure).text;
    expect(text, startsWith(prefix));
    expect(text.length, greaterThan(prefix.length));
  });

  test("run returns a failing command's exit code and output as a "
      'Right', () async {
    final ProcResult proc = right(
      await git.run(<String>['rev-parse', '--verify', 'no-such-ref']),
    );
    expect(proc.exitCode, isNot(0));
    final ProcResult ok = right(
      await git.run(<String>['log', '-1', '--format=%s']),
    );
    expect(ok.exitCode, 0);
    expect(ok.stdout.trim(), 'init');
  });

  test('branch and head name the checked-out branch and commit', () async {
    await f.git(<String>['checkout', '-q', '-b', 'feat-x']);
    f.write('a.txt', 'a');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'second']);
    expect(right(await git.branch()), 'feat-x');
    expect(right(await git.head()), await f.git(<String>['rev-parse', 'HEAD']));
  });

  test('branchExists is true for a local branch and false for a missing '
      'one', () async {
    expect(right(await git.branchExists('main')), isTrue);
    expect(right(await git.branchExists('nope')), isFalse);
  });

  test('dirty lists modified, added, deleted, renamed and untracked paths '
      'as Git.dirty does (A4)', () async {
    f
      ..write('keep.txt', 'one\ntwo\nthree\nfour\n')
      ..write('gone.txt', 'bye\n')
      ..write('old name.txt', 'rename me\nrename me\nrename me\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'files']);

    f
      ..write('keep.txt', 'changed\n')
      ..write('added.txt', 'new\n');
    await f.git(<String>['add', 'added.txt']);
    await f.git(<String>['rm', '-q', 'gone.txt']);
    await f.git(<String>['mv', 'old name.txt', 'new name.txt']);
    f.write('untracked.txt', 'u\n');

    expect(
      right(await git.dirty()),
      orderedEquals(<dynamic>[
        'added.txt',
        'gone.txt',
        'keep.txt',
        'new name.txt',
        'untracked.txt',
      ]),
    );
  });

  Future<(String, GitRepository)> linked() async {
    final String dir = p.join(
      f.dir.parent.path,
      '${p.basename(f.dir.path)}_wt',
    );
    await f.git(<String>['worktree', 'add', '-q', '--detach', dir]);
    addTearDown(() {
      final Directory d = Directory(dir);
      if (d.existsSync()) {
        d.deleteSync(recursive: true);
      }
    });
    return (
      dir,
      GitRepository(
        Workspace(dir, const IoShell(), files: const IoFileStore()),
        InfraRetry(clock: const SystemClock()),
      ),
    );
  }

  test('topLevel answers the repository root (A7)', () async {
    final String top = right(await git.topLevel());
    expect(FileSystemEntity.identicalSync(top, f.dir.path), isTrue);
  });

  test('topLevel outside a repository is a gate failure saying not inside a '
      'git repository (A7)', () async {
    final Directory out = Directory.systemTemp.createTempSync(
      'agentctl_nogit_',
    );
    addTearDown(() => out.deleteSync(recursive: true));
    final GitRepository outside = GitRepository(
      Workspace(out.path, const IoShell(), files: const IoFileStore()),
      InfraRetry(clock: const SystemClock()),
    );
    final Failure? failure = (await outside.topLevel()).getLeft().toNullable();
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure x) => x.message,
        'message',
        'not inside a git repository',
      ),
    );
  });

  test('mainWorktree from a linked worktree answers the main checkout '
      '(A9)', () async {
    final (_, GitRepository wt) = await linked();
    final String? main = right(await wt.mainWorktree());
    expect(main, isNotNull);
    expect(FileSystemEntity.identicalSync(main!, f.dir.path), isTrue);
  });

  test("commonDir from a linked worktree answers the main checkout's git dir "
      '(A9)', () async {
    final (_, GitRepository wt) = await linked();
    final String common = right(await wt.commonDir());
    expect(
      FileSystemEntity.identicalSync(common, p.join(f.dir.path, '.git')),
      isTrue,
    );
  });

  test('configValue answers a set key (A9)', () async {
    await f.git(<String>['config', 'core.worktree', '/x']);
    expect(right(await git.configValue('core.worktree')), '/x');
  });

  test('configValue answers null for an unset key (A9)', () async {
    expect(right(await git.configValue('core.worktree')), isNull);
  });
}
