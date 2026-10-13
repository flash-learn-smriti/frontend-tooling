import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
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
}
