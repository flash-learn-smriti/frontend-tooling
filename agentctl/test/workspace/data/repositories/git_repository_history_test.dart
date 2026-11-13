import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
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

  T right<T>(Either<Failure, T> e) =>
      e.getOrElse((l) => fail('expected Right, got Left: ${l.message}'));

  /// Commits [file] with [trailers] as `Agent-` lines and returns the sha.
  Future<String> commitWith(
    String file,
    String subject,
    Map<String, String> trailers,
  ) async {
    f.write(file, '$subject\n');
    await f.git(['add', '.']);
    await f.git([
      'commit',
      '-q',
      '-m',
      subject,
      if (trailers.isNotEmpty) '-m',
      if (trailers.isNotEmpty)
        [for (final e in trailers.entries) 'Agent-${e.key}: ${e.value}']
            .join('\n'),
    ]);
    return f.git(['rev-parse', 'HEAD']);
  }

  test('findTrailerCommit finds the newest commit carrying every trailer, '
      'null when none does', () async {
    final first = await commitWith('a.txt', 'one', {
      'Topic': 'topic',
      'Step': '01-01',
    });
    await commitWith('b.txt', 'two', {'Topic': 'topic', 'Step': '01-02'});
    final third = await commitWith('c.txt', 'three', {
      'Topic': 'topic',
      'Step': '01-01',
    });

    expect(
      right(await git.findTrailerCommit({'Topic': 'topic', 'Step': '01-01'})),
      third,
    );
    expect(right(await git.findTrailerCommit({'Step': '01-02'})), isNot(first));
    expect(right(await git.findTrailerCommit({'Step': '01-02'})), isNotNull);
    expect(
      right(await git.findTrailerCommit({'Topic': 'other', 'Step': '01-01'})),
      isNull,
    );
  });

  test('trailerCommits lists every matching commit newest first', () async {
    final first = await commitWith('a.txt', 'one', {'Step': '01-01'});
    await commitWith('b.txt', 'two', {'Step': '01-02'});
    final third = await commitWith('c.txt', 'three', {'Step': '01-01'});

    expect(right(await git.trailerCommits({'Step': '01-01'})), [third, first]);
    expect(right(await git.trailerCommits({'Step': '09-09'})), isEmpty);
  });

  test('commitsSince parses the commits on HEAD that are not on base, '
      'oldest first', () async {
    final base = await f.git(['rev-parse', 'HEAD']);
    final one = await commitWith('a.txt', 'first change', {
      'Topic': 'topic',
      'Step': '01-01',
    });
    final two = await commitWith('b.txt', 'second change', {});

    final commits = right(await git.commitsSince(base));
    expect(commits.map((c) => c.sha), [one, two]);
    expect(commits.map((c) => c.subject), ['first change', 'second change']);
    expect(commits.first.topic, 'topic');
    expect(commits.first.step, '01-01');
    expect(commits.last.isAgent, isFalse);
    expect(right(await git.commitsSince('HEAD')), isEmpty);
  });

  test('parseLog reads a record\'s fourth field as its time, in UTC (A23)', () {
    final commits = parseLog(
      'abc\x1fsubject\x1fbody\x1f2026-10-30T12:00:00+06:00\x1e',
    );

    expect(commits.single.time, DateTime.utc(2026, 10, 30, 6));
    expect(commits.single.time!.isUtc, isTrue);
  });

  test('parseLog of a record with three fields has no time (A23)', () {
    final commits = parseLog('abc\x1fsubject\x1fbody\x1e');

    expect(commits.single.subject, 'subject');
    expect(commits.single.time, isNull);
  });

  test('commitsSince gives each commit its committer time (A23)', () async {
    final base = await f.git(['rev-parse', 'HEAD']);
    await commitWith('a.txt', 'timed change', {});

    final expected = DateTime.parse(await f.git(['log', '-1', '--format=%cI']))
        .toUtc();
    final commits = right(await git.commitsSince(base));

    expect(commits.single.time, expected);
  });

  test('remoteBranchExists and isAncestor answer from origin\'s refs and '
      'the commit graph', () async {
    final remote = Directory.systemTemp.createTempSync('agentctl_origin_');
    addTearDown(() => remote.deleteSync(recursive: true));
    await f.git(['init', '-q', '--bare', remote.path]);
    // receive-pack's detached `git maintenance --auto` would race the teardown's delete.
    await f.git(['-C', remote.path, 'config', 'receive.autogc', 'false']);
    await f.git(['remote', 'add', 'origin', remote.path]);
    await f.git(['push', '-q', 'origin', 'main']);
    await f.git(['fetch', '-q', 'origin']);

    expect(right(await git.remoteBranchExists('main')), isTrue);
    expect(right(await git.remoteBranchExists('nope')), isFalse);

    final base = await f.git(['rev-parse', 'HEAD']);
    final next = await commitWith('a.txt', 'next', {});
    expect(right(await git.isAncestor(base, next)), isTrue);
    expect(right(await git.isAncestor(next, base)), isFalse);
  });

  test('merge reports merged, then upToDate on a second merge of the same '
      'ref', () async {
    await f.git(['switch', '-q', '-c', 'side']);
    await commitWith('side.txt', 'side work', {});
    await f.git(['switch', '-q', 'main']);
    await commitWith('main.txt', 'main work', {});

    expect(
      right(await git.merge('side', message: 'merge side')),
      MergeOutcome.merged,
    );
    expect(await f.lastSubject(), 'merge side');
    expect(
      right(await git.merge('side', message: 'merge side again')),
      MergeOutcome.upToDate,
    );
  });

  test('merge of a conflicting ref aborts and reports conflict, leaving the '
      'tree clean', () async {
    f.write('shared.txt', 'base\n');
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'shared']);
    await f.git(['switch', '-q', '-c', 'side']);
    await commitWith('shared.txt', 'side edit', {});
    await f.git(['switch', '-q', 'main']);
    final mainHead = await commitWith('shared.txt', 'main edit', {});

    expect(
      right(await git.merge('side', message: 'merge side')),
      MergeOutcome.conflict,
    );
    expect(await f.git(['rev-parse', 'HEAD']), mainHead);
    expect(await f.git(['status', '--porcelain']), isEmpty);
  });

  test('mergeBase answers the merge base of two refs (A7)', () async {
    final head = await f.git(['rev-parse', 'HEAD']);
    expect(right(await git.mergeBase('HEAD', 'main')), head);
  });

  test("mergeBase of an unknown ref is a gate failure holding git's output "
      '(A7)', () async {
    final failure = (await git.mergeBase(
      'HEAD',
      'origin/nope',
    )).getLeft().toNullable();
    expect(failure, isA<GateFailure>());
    expect(failure!.message, contains('origin/nope'));
  });

  test('commitsOn answers every commit reachable from the revision, newest '
      'first, with trailers (A8)', () async {
    final first = await f.git(['rev-parse', 'HEAD']);
    f.write('a.txt', 'a');
    await f.git(['add', '.']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'second',
      '-m',
      'Agent-Topic: demo\nAgent-Step: 01-01',
    ]);
    final second = await f.git(['rev-parse', 'HEAD']);

    final commits = right(await git.commitsOn('HEAD'));
    expect(commits.map((c) => c.sha), [second, first]);
    expect(commits.map((c) => c.subject), ['second', 'init']);
    expect(commits.first.trailers, {'Topic': 'demo', 'Step': '01-01'});
    expect(commits.last.trailers, isEmpty);
  });

  test('commitsOn of an unknown revision is a failure (A8)', () async {
    final failure = (await git.commitsOn('nope')).getLeft().toNullable();
    expect(failure, isA<GateFailure>());
  });
}
