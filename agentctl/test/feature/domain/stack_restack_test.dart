import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/feature/presentation/rollback.dart' show rollback;
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart' show chainFixture;
import '../../support/fake_board.dart';
import '../../support/fake_github.dart';

class _CommentGitHub extends FakeGitHub {
  final List<String> closeComments = <String>[];

  @override
  Future<Either<Failure, Unit>> closeIssue(int number, {String? comment}) {
    closeComments.add(comment ?? '');
    return super.closeIssue(number, comment: comment);
  }
}

void main() {
  late Fixture f;
  late Directory origin;
  late _CommentGitHub gh;
  late String sha01;
  late String sha02;

  Future<String> remote(String branch) =>
      f.git(<String>['rev-parse', 'origin/$branch']);

  Future<bool> isAncestor(String a, String b) async =>
      (await f.ws.run('git', <String>['merge-base', '--is-ancestor', a, b])).ok;

  Future<List<String>> restackTopic({BoardRepositoryInterface? board}) async {
    final List<String> lines = await restack(
      f.ws,
      'topic',
      Plan.load(f.ws, 'topic'),
      gh,
      board: board,
      repo: repoFor(f.ws),
    );
    return lines;
  }

  void prs({String lower = 'OPEN', String upper = 'OPEN'}) {
    gh.prs['feat-topic--01'] = PullRequest(
      1,
      'https://pr/1',
      lower,
      base: 'feat-topic',
      headOid: sha01,
    );
    gh.prs['feat-topic--02'] = PullRequest(
      2,
      'https://pr/2',
      upper,
      base: 'feat-topic--01',
      headOid: sha02,
    );
  }

  setUp(() async {
    (f, origin) = await chainFixture();
    gh = _CommentGitHub();
    f.write(
      'docs/specs/topic/chains/02-second/02-01-c.md',
      stepFile(id: '02-01'),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'plan chain 02']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
    for (final (String branch, String file) in <(String, String)>[
      ('feat-topic--01', 'one.txt'),
      ('feat-topic--02', 'two.txt'),
    ]) {
      await f.git(<String>['switch', '-q', '-c', branch]);
      f.write(file, '$file\n');
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'work $file']);
      await f.git(<String>['push', '-q', '-u', 'origin', branch]);
      if (branch.endsWith('01')) {
        sha01 = await f.git(<String>['rev-parse', 'HEAD']);
      }
    }
    sha02 = await f.git(<String>['rev-parse', 'HEAD']);
    await f.git(<String>['switch', '-q', 'feat-topic']);
    prs();
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
  });

  Future<void> mergeChain01({bool squash = false}) async {
    await f.git(
      squash
          ? <String>['merge', '-q', '--squash', 'feat-topic--01']
          : <String>[
              'merge',
              '-q',
              '--no-ff',
              '-m',
              'Merge chain 01',
              'feat-topic--01',
            ],
    );
    if (squash) {
      await f.git(<String>['commit', '-q', '-m', 'chain 01 (squashed)']);
    }
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
  }

  test('after chain 01 merges, chain 02 retargets to the feature branch and merges in fast-forward (A11)', () async {
    await mergeChain01();
    prs(lower: 'MERGED');
    await f.git(<String>['branch', '-q', '-D', 'feat-topic--02']);
    gh.issuesByTitle['[topic] Chain 01'] = const Issue(11, 'u', 'OPEN');

    expect(await restackTopic(), <String>[
      'chain 02: retargeted to feat-topic, merged origin/feat-topic',
    ]);

    expect(gh.prs['feat-topic--02']!.base, 'feat-topic');
    expect(gh.events, contains('retarget 2 feat-topic'));
    expect(gh.events, contains('close 11'));
    await f.git(<String>['fetch', '-q', 'origin']);
    expect(
      await isAncestor('origin/feat-topic', 'origin/feat-topic--02'),
      isTrue,
    );
    expect(await isAncestor(sha02, await remote('feat-topic--02')), isTrue);
    expect(
      await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
      'feat-topic',
    );
    expect(await f.git(<String>['status', '--porcelain']), isEmpty);
  });

  test("a merged chain's issue card moves to Done; its PR stays off the "
      'board', () async {
    await mergeChain01();
    prs(lower: 'MERGED');
    gh.issuesByTitle['[topic] Chain 01'] = const Issue(11, 'u', 'OPEN');
    final FakeBoard board = FakeBoard();

    await restackTopic(board: board);

    expect(board.statuses[11], BoardStatus.done);
    expect(board.statuses.containsKey(1), isFalse);
    expect(board.statuses.containsKey(2), isFalse);
  });

  test(
    'a stale local chain branch is fast-forwarded before the merge',
    () async {
      await f.git(<String>['switch', '-q', 'feat-topic--02']);
      f.write('three.txt', 'three\n');
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'late work']);
      await f.git(<String>['push', '-q', 'origin', 'feat-topic--02']);
      await f.git(<String>['reset', '-q', '--hard', 'HEAD~1']);
      await f.git(<String>['switch', '-q', 'feat-topic']);
      await mergeChain01();
      prs(lower: 'MERGED');
      final String pushed = await remote('feat-topic--02');

      await restackTopic();

      expect(await isAncestor(pushed, await remote('feat-topic--02')), isTrue);
    },
  );

  test('a squash-merged chain 01 stops restack with merge-commit advice and pushes nothing (A12)', () async {
    await mergeChain01(squash: true);
    prs(lower: 'MERGED');
    await expectLater(
      restackTopic(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(
            contains('chain 01 was squash-merged'),
            contains('merge commit'),
            contains('https://pr/1'),
          ),
        ),
      ),
    );
    expect(await remote('feat-topic--02'), sha02);
    expect(gh.events, isNot(contains('retarget 2 feat-topic')));
  });

  test('a chain 01 PR closed without merging stops restack with the exact '
      'error and touches no branch (A13)', () async {
    prs(lower: 'CLOSED');
    await expectLater(
      restackTopic(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'chain 01 was closed without merging: https://pr/1',
        ),
      ),
    );
    expect(await remote('feat-topic--02'), sha02);
    expect(await f.git(<String>['rev-parse', 'feat-topic--02']), sha02);
    expect(
      await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
      'feat-topic',
    );
    expect(gh.events, isEmpty);
  });

  test(
    'chain 02 merged while chain 01 is unmerged stops restack with the exact '
    'error and touches no branch (A17)',
    () async {
      prs(upper: 'MERGED');
      await expectLater(
        restackTopic(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'chain 02 was merged before chain 01',
          ),
        ),
      );
      expect(await remote('feat-topic--02'), sha02);
      expect(
        await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
        'feat-topic',
      );
      expect(gh.events, isEmpty);
    },
  );

  test(
    "a merged chain's open issue is closed with the accepted comment",
    () async {
      await mergeChain01();
      prs(lower: 'MERGED');
      gh.issuesByTitle['[topic] Chain 01'] = const Issue(11, 'u', 'OPEN');

      await restackTopic();

      expect(gh.closeComments, <String>['Accepted: https://pr/1 was merged.']);
      expect(gh.events, contains('close 11'));
    },
  );

  test(
    'a merged chain whose issue is already closed is not closed again',
    () async {
      await mergeChain01();
      prs(lower: 'MERGED');
      gh.issuesByTitle['[topic] Chain 01'] = const Issue(11, 'u', 'CLOSED');

      await restackTopic();

      expect(gh.closeComments, isEmpty);
      expect(gh.events, isNot(contains('close 11')));
    },
  );

  test('restack with nothing merged or changed takes no action', () async {
    expect(await restackTopic(), isEmpty);
    expect(await remote('feat-topic--02'), sha02);
    expect(gh.events, isEmpty);
    expect(
      await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
      'feat-topic',
    );
  });

  Future<void> makeConflictOnOne() async {
    await f.git(<String>['switch', '-q', 'feat-topic--02']);
    f.write('one.txt', 'chain 02 edit\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'edit one']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic--02']);
    await f.git(<String>['switch', '-q', 'feat-topic']);
    f.write('one.txt', 'feature edit\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'edit one on feature']);
    await f.git(<String>[
      'merge',
      '-q',
      '--no-ff',
      '-m',
      'Merge chain 01',
      'feat-topic--01',
      '-X',
      'ours',
    ]);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
  }

  test('a conflicting merge restores the branch restack started on', () async {
    await makeConflictOnOne();
    await f.git(<String>['switch', '-q', 'feat-topic--01']);
    prs(lower: 'MERGED');

    await expectLater(
      restackTopic(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'restack: merging origin/feat-topic into feat-topic--02 '
              'conflicts — resolve by hand with an Agent-Phase: human commit, '
              'then re-run',
        ),
      ),
    );
    expect(
      await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
      'feat-topic--01',
    );
    expect(await f.git(<String>['status', '--porcelain']), isEmpty);
  });

  test(
    'a conflicting merge aborts, pushes nothing and stops restack',
    () async {
      await makeConflictOnOne();
      prs(lower: 'MERGED');
      final String before = await remote('feat-topic--02');

      await expectLater(
        restackTopic(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            contains('conflict'),
          ),
        ),
      );
      expect(await remote('feat-topic--02'), before);
      expect(gh.prs['feat-topic--02']!.base, 'feat-topic--01');
      expect(
        await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
        'feat-topic',
      );
      expect(await f.git(<String>['status', '--porcelain']), isEmpty);
    },
  );

  Future<void> fixChain01(String file, String text) async {
    await f.git(<String>['switch', '-q', 'feat-topic--01']);
    f.write(file, text);
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'human fix on chain 01']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic--01']);
    await f.git(<String>['switch', '-q', 'feat-topic']);
  }

  test(
    'a human fix pushed to chain 01 is merged into chain 02 (A14)',
    () async {
      await fixChain01('fix.txt', 'fix\n');
      final String fix = await remote('feat-topic--01');

      expect(await restackTopic(), <String>[
        'chain 02: merged origin/feat-topic--01',
      ]);

      await f.git(<String>['fetch', '-q', 'origin']);
      expect(await isAncestor(fix, await remote('feat-topic--02')), isTrue);
      expect(await isAncestor(sha02, await remote('feat-topic--02')), isTrue);
      expect(gh.prs['feat-topic--02']!.base, 'feat-topic--01');
      expect(gh.events, isEmpty);
      expect(
        await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
        'feat-topic',
      );
      expect(await restackTopic(), isEmpty, reason: 'nothing left to carry up');
    },
  );

  test(
    'a conflicting human fix aborts the merge, pushes nothing and stops (A14)',
    () async {
      await fixChain01('two.txt', 'chain 01 fix\n');

      await expectLater(
        restackTopic(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            allOf(contains('conflicts'), contains('Agent-Phase: human')),
          ),
        ),
      );

      expect(await remote('feat-topic--02'), sha02);
      expect(
        await f.git(<String>['rev-parse', '--abbrev-ref', 'HEAD']),
        'feat-topic',
      );
      expect(await f.git(<String>['status', '--porcelain']), isEmpty);
    },
  );

  test('a running chain gets no merge, only its retarget', () async {
    await mergeChain01();
    prs(lower: 'MERGED');

    final List<String> lines = await restack(
      f.ws,
      'topic',
      Plan.load(f.ws, 'topic'),
      gh,
      running: 'feat-topic--02',
      repo: repoFor(f.ws),
    );

    expect(lines, <String>['chain 02: retargeted to feat-topic']);
    expect(gh.prs['feat-topic--02']!.base, 'feat-topic');
    expect(await remote('feat-topic--02'), sha02);
  });

  test(
    'rollback refuses to reset a chain while a higher chain branch exists',
    () async {
      await f.git(<String>['switch', '-q', 'feat-topic--01']);
      await expectLater(
        rollback(
          f.ws,
          'topic',
          '01-01',
          gh,
          (_) {},
          yes: true,
          repoFor: repoFor,
          state: StatePaths(f.dir.path, files: f.ws.files),
        ),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            allOf(contains('feat-topic--02'), contains('roll back')),
          ),
        ),
      );
      expect(await remote('feat-topic--01'), sha01);
    },
  );

  test('restack over three chains makes one PR query', () async {
    f.write(
      'docs/specs/topic/chains/03-third/03-01-d.md',
      stepFile(id: '03-01'),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'plan chain 03']);
    gh.prs['feat-topic--03'] = const PullRequest(
      3,
      'https://pr/3',
      'OPEN',
      base: 'feat-topic--02',
    );

    await restackTopic();

    expect(gh.calls.where((String c) => c == 'findPrs'), hasLength(1));
    expect(gh.calls, isNot(contains('findPr')));
  });

  test(
    'restack uses the PRs it is handed instead of asking for them',
    () async {
      final Map<String, PullRequest> seen = await gh
          .findPrs(headPrefix: 'feat-topic')
          .orThrow();
      gh.calls.clear();

      await restack(
        f.ws,
        'topic',
        Plan.load(f.ws, 'topic'),
        gh,
        prs: seen,
        repo: repoFor(f.ws),
      );

      expect(gh.calls, isNot(contains('findPrs')));
      expect(gh.calls, isNot(contains('findPr')));
    },
  );

  test('restack refuses to start with a dirty tree', () async {
    f.write('scratch.txt', 'x\n');
    await expectLater(restackTopic(), throwsA(isA<GateError>()));
  });

  test('restack asks the repo it is given, not one of its own', () async {
    final _DirtyGit git = _DirtyGit(f.ws);
    await expectLater(
      restack(
        f.ws,
        'topic',
        Plan.load(f.ws, 'topic'),
        gh,
        repo: Repo(f.ws, environment: const <String, String>{}, git: git),
      ),
      throwsA(isA<GateError>()),
    );
    expect(git.asked, isTrue);
  });
}

class _DirtyGit extends GitRepository {
  _DirtyGit(Workspace ws) : super(ws, InfraRetry(clock: const SystemClock()));

  bool asked = false;

  @override
  Future<Either<Failure, List<Change>>> uncommitted() async {
    asked = true;
    return right(<Change>[const Change('M', 'lib/x.dart')]);
  }
}
