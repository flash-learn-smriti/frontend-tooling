import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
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

  T right<T>(Either<Failure, T> e) => e.getOrElse(
    (Failure l) => fail('expected Right, got Left: ${l.message}'),
  );

  Future<String> commitWith(
    String file,
    String subject,
    Map<String, String> trailers,
  ) async {
    f.write(file, '$subject\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      subject,
      if (trailers.isNotEmpty) '-m',
      if (trailers.isNotEmpty)
        <String>[
          for (final MapEntry<String, String> e in trailers.entries)
            'Agent-${e.key}: ${e.value}',
        ].join('\n'),
    ]);
    return f.git(<String>['rev-parse', 'HEAD']);
  }

  test('findTrailerCommit finds the newest commit carrying every trailer, '
      'null when none does', () async {
    final String first = await commitWith('a.txt', 'one', <String, String>{
      'Topic': 'topic',
      'Step': '01-01',
    });
    await commitWith('b.txt', 'two', <String, String>{
      'Topic': 'topic',
      'Step': '01-02',
    });
    final String third = await commitWith('c.txt', 'three', <String, String>{
      'Topic': 'topic',
      'Step': '01-01',
    });

    expect(
      right(
        await git.findTrailerCommit(<String, String>{
          'Topic': 'topic',
          'Step': '01-01',
        }),
      ),
      third,
    );
    expect(
      right(await git.findTrailerCommit(<String, String>{'Step': '01-02'})),
      isNot(first),
    );
    expect(
      right(await git.findTrailerCommit(<String, String>{'Step': '01-02'})),
      isNotNull,
    );
    expect(
      right(
        await git.findTrailerCommit(<String, String>{
          'Topic': 'other',
          'Step': '01-01',
        }),
      ),
      isNull,
    );
  });

  test('trailerCommits lists every matching commit newest first', () async {
    final String first = await commitWith('a.txt', 'one', <String, String>{
      'Step': '01-01',
    });
    await commitWith('b.txt', 'two', <String, String>{'Step': '01-02'});
    final String third = await commitWith('c.txt', 'three', <String, String>{
      'Step': '01-01',
    });

    expect(
      right(await git.trailerCommits(<String, String>{'Step': '01-01'})),
      <String>[third, first],
    );
    expect(
      right(await git.trailerCommits(<String, String>{'Step': '09-09'})),
      isEmpty,
    );
  });

  test('commitsSince parses the commits on HEAD that are not on base, '
      'oldest first', () async {
    final String base = await f.git(<String>['rev-parse', 'HEAD']);
    final String one = await commitWith(
      'a.txt',
      'first change',
      <String, String>{'Topic': 'topic', 'Step': '01-01'},
    );
    final String two = await commitWith(
      'b.txt',
      'second change',
      <String, String>{},
    );

    final List<TrailerCommit> commits = right(await git.commitsSince(base));
    expect(commits.map((TrailerCommit c) => c.sha), <String>[one, two]);
    expect(commits.map((TrailerCommit c) => c.subject), <String>[
      'first change',
      'second change',
    ]);
    expect(commits.first.topic, 'topic');
    expect(commits.first.step, '01-01');
    expect(commits.last.isAgent, isFalse);
    expect(right(await git.commitsSince('HEAD')), isEmpty);
  });

  test("parseLog reads a record's fourth field as its time, in UTC (A23)", () {
    final List<TrailerCommit> commits = parseLog(
      'abc\x1fsubject\x1fbody\x1f2026-10-30T12:00:00+06:00\x1e',
    );

    expect(commits.single.time, DateTime.utc(2026, 10, 30, 6));
    expect(commits.single.time!.isUtc, isTrue);
  });

  test('parseLog of a record with three fields has no time (A23)', () {
    final List<TrailerCommit> commits = parseLog('abc\x1fsubject\x1fbody\x1e');

    expect(commits.single.subject, 'subject');
    expect(commits.single.time, isNull);
  });

  test('commitsSince gives each commit its committer time (A23)', () async {
    final String base = await f.git(<String>['rev-parse', 'HEAD']);
    await commitWith('a.txt', 'timed change', <String, String>{});

    final DateTime expected = DateTime.parse(
      await f.git(<String>['log', '-1', '--format=%cI']),
    ).toUtc();
    final List<TrailerCommit> commits = right(await git.commitsSince(base));

    expect(commits.single.time, expected);
  });

  test("remoteBranchExists and isAncestor answer from origin's refs and "
      'the commit graph', () async {
    final Directory remote = Directory.systemTemp.createTempSync(
      'agentctl_origin_',
    );
    addTearDown(() => remote.deleteSync(recursive: true));
    await f.git(<String>['init', '-q', '--bare', remote.path]);
    // ponytail: Sets `receive.autogc` to false because receive-pack's detached
    // `git maintenance --auto` would race the teardown's delete.
    await f.git(<String>[
      '-C',
      remote.path,
      'config',
      'receive.autogc',
      'false',
    ]);
    await f.git(<String>['remote', 'add', 'origin', remote.path]);
    await f.git(<String>['push', '-q', 'origin', 'main']);
    await f.git(<String>['fetch', '-q', 'origin']);

    expect(right(await git.remoteBranchExists('main')), isTrue);
    expect(right(await git.remoteBranchExists('nope')), isFalse);

    final String base = await f.git(<String>['rev-parse', 'HEAD']);
    final String next = await commitWith('a.txt', 'next', <String, String>{});
    expect(right(await git.isAncestor(base, next)), isTrue);
    expect(right(await git.isAncestor(next, base)), isFalse);
  });

  test('merge reports merged, then upToDate on a second merge of the same '
      'ref', () async {
    await f.git(<String>['switch', '-q', '-c', 'side']);
    await commitWith('side.txt', 'side work', <String, String>{});
    await f.git(<String>['switch', '-q', 'main']);
    await commitWith('main.txt', 'main work', <String, String>{});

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
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'shared']);
    await f.git(<String>['switch', '-q', '-c', 'side']);
    await commitWith('shared.txt', 'side edit', <String, String>{});
    await f.git(<String>['switch', '-q', 'main']);
    final String mainHead = await commitWith(
      'shared.txt',
      'main edit',
      <String, String>{},
    );

    expect(
      right(await git.merge('side', message: 'merge side')),
      MergeOutcome.conflict,
    );
    expect(await f.git(<String>['rev-parse', 'HEAD']), mainHead);
    expect(await f.git(<String>['status', '--porcelain']), isEmpty);
  });

  test('mergeBase answers the merge base of two refs (A7)', () async {
    final String head = await f.git(<String>['rev-parse', 'HEAD']);
    expect(right(await git.mergeBase('HEAD', 'main')), head);
  });

  test("mergeBase of an unknown ref is a gate failure holding git's output "
      '(A7)', () async {
    final Failure? failure = (await git.mergeBase(
      'HEAD',
      'origin/nope',
    )).getLeft().toNullable();
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure f) => f.message,
        'message',
        contains('origin/nope'),
      ),
    );
  });

  test('commitsOn answers every commit reachable from the revision, newest '
      'first, with trailers (A8)', () async {
    final String first = await f.git(<String>['rev-parse', 'HEAD']);
    f.write('a.txt', 'a');
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'second',
      '-m',
      'Agent-Topic: demo\nAgent-Step: 01-01',
    ]);
    final String second = await f.git(<String>['rev-parse', 'HEAD']);

    final List<TrailerCommit> commits = right(await git.commitsOn('HEAD'));
    expect(commits.map((TrailerCommit c) => c.sha), <String>[second, first]);
    expect(commits.map((TrailerCommit c) => c.subject), <String>[
      'second',
      'init',
    ]);
    expect(commits.first.trailers, <String, String>{
      'Topic': 'demo',
      'Step': '01-01',
    });
    expect(commits.last.trailers, isEmpty);
  });

  test('commitsOn of an unknown revision is a failure (A8)', () async {
    final Failure? failure = (await git.commitsOn('nope'))
        .getLeft()
        .toNullable();
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure f) => f.message,
        'message',
        contains('nope'),
      ),
    );
  });
}
