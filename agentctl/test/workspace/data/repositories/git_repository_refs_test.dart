import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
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

  T right<T>(Either<Failure, T> e) =>
      e.getOrElse((l) => fail('expected Right, got Left: ${l.message}'));

  test("out returns git's trimmed stdout (A4)", () async {
    final r = await git.out(['log', '-1', '--format=%s']);
    expect(right(r), 'init');
  });

  test("out returns Failure.gate 'git <args> failed: <stderr>' when git "
      'fails (A4)', () async {
    final r = await git.out(['rev-parse', '--verify', 'no-such-ref']);
    final failure = r.getLeft().toNullable();
    expect(failure, isA<GateFailure>());
    const prefix = 'git rev-parse --verify no-such-ref failed: ';
    final text = (failure! as GateFailure).text;
    expect(text, startsWith(prefix));
    expect(text.length, greaterThan(prefix.length));
  });

  test("run returns a failing command's exit code and output as a "
      'Right', () async {
    final proc = right(await git.run(['rev-parse', '--verify', 'no-such-ref']));
    expect(proc.exitCode, isNot(0));
    final ok = right(await git.run(['log', '-1', '--format=%s']));
    expect(ok.exitCode, 0);
    expect(ok.stdout.trim(), 'init');
  });

  test('branch and head name the checked-out branch and commit', () async {
    await f.git(['checkout', '-q', '-b', 'feat-x']);
    f.write('a.txt', 'a');
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'second']);
    expect(right(await git.branch()), 'feat-x');
    expect(right(await git.head()), await f.git(['rev-parse', 'HEAD']));
  });

  test('branchExists is true for a local branch and false for a missing '
      'one', () async {
    expect(right(await git.branchExists('main')), isTrue);
    expect(right(await git.branchExists('nope')), isFalse);
  });

  test('dirty lists modified, added, deleted, renamed and untracked paths '
      'as Git.dirty does (A4)', () async {
    f.write('keep.txt', 'one\ntwo\nthree\nfour\n');
    f.write('gone.txt', 'bye\n');
    f.write('old name.txt', 'rename me\nrename me\nrename me\n');
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'files']);

    f.write('keep.txt', 'changed\n'); // modified
    f.write('added.txt', 'new\n');
    await f.git(['add', 'added.txt']); // added
    await f.git(['rm', '-q', 'gone.txt']); // deleted
    await f.git(['mv', 'old name.txt', 'new name.txt']); // renamed
    f.write('untracked.txt', 'u\n'); // untracked

    expect(
      right(await git.dirty()),
      unorderedEquals([
        'keep.txt',
        'added.txt',
        'gone.txt',
        'new name.txt',
        'untracked.txt',
      ]),
    );
  });

  /// A linked worktree of the fixture, and a git over it.
  Future<(String, GitRepository)> linked() async {
    final dir = p.join(f.dir.parent.path, '${p.basename(f.dir.path)}_wt');
    await f.git(['worktree', 'add', '-q', '--detach', dir]);
    addTearDown(() {
      final d = Directory(dir);
      if (d.existsSync()) d.deleteSync(recursive: true);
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
    final top = right(await git.topLevel());
    expect(
      Directory(top).resolveSymbolicLinksSync(),
      f.dir.resolveSymbolicLinksSync(),
    );
  });

  test('topLevel outside a repository is a gate failure saying not inside a '
      'git repository (A7)', () async {
    final out = Directory.systemTemp.createTempSync('agentctl_nogit_');
    addTearDown(() => out.deleteSync(recursive: true));
    final outside = GitRepository(
      Workspace(out.path, const IoShell(), files: const IoFileStore()),
      InfraRetry(clock: const SystemClock()),
    );
    final failure = (await outside.topLevel()).getLeft().toNullable();
    expect(failure, isA<GateFailure>());
    expect(failure!.message, 'not inside a git repository');
  });

  test('mainWorktree from a linked worktree answers the main checkout '
      '(A9)', () async {
    final (_, wt) = await linked();
    final main = right(await wt.mainWorktree());
    expect(main, isNotNull);
    expect(
      Directory(main!).resolveSymbolicLinksSync(),
      f.dir.resolveSymbolicLinksSync(),
    );
  });

  test("commonDir from a linked worktree answers the main checkout's git dir "
      '(A9)', () async {
    final (_, wt) = await linked();
    final common = right(await wt.commonDir());
    expect(
      Directory(common).resolveSymbolicLinksSync(),
      Directory(p.join(f.dir.path, '.git')).resolveSymbolicLinksSync(),
    );
  });

  test('configValue answers a set key (A9)', () async {
    await f.git(['config', 'core.worktree', '/x']);
    expect(right(await git.configValue('core.worktree')), '/x');
  });

  test('configValue answers null for an unset key (A9)', () async {
    expect(right(await git.configValue('core.worktree')), isNull);
  });
}
