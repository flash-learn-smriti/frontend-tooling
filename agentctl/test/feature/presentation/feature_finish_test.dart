import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/feature_finish.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_board.dart';
import '../../support/fake_github.dart';
import '../../support/recording_shell.dart';

void main() {
  late Fixture f;
  late StatePaths state;
  late FakeGitHub gh;
  late List<String> said;
  late String wt;

  setUp(() async {
    f = await Fixture.create();
    await f.git(<String>['branch', 'feat-topic']);
    state = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
      files: const IoFileStore(),
    );
    gh = FakeGitHub()
      ..prs['feat-topic'] = const PullRequest(
        9,
        'u',
        'MERGED',
        base: 'dev',
        head: 'feat-topic',
      );
    said = <String>[];
    wt = p.join(p.dirname(f.dir.path), '${p.basename(f.dir.path)}-wk-topic');
  });
  tearDown(() async {
    if (Directory(wt).existsSync()) {
      Directory(wt).deleteSync(recursive: true);
    }
    await f.ws.run('git', <String>['worktree', 'prune']);
    f.dispose();
    if (Directory(state.dir).existsSync()) {
      Directory(state.dir).deleteSync(recursive: true);
    }
  });

  Future<GateResult> finish({bool yes = true, FakeBoard? board}) =>
      featureFinish(
        f.ws,
        'topic',
        gh,
        said.add,
        yes: yes,
        repoFor: repoFor,
        state: state,
        board: board,
      );

  Future<bool> branchExists(String name) async =>
      (await f.ws.run('git', <String>['rev-parse', '--verify', '-q', name])).ok;

  Future<void> addWorktree() async {
    await f.git(<String>['worktree', 'add', '-q', '--detach', wt, 'HEAD']);
  }

  test('refuses to run from a feature worktree', () async {
    final Workspace inWorktree = Workspace(
      p.join(f.dir.path, 'demo-wk-topic'),
      f.ws.shell,
      files: f.ws.files,
    );

    await expectLater(
      featureFinish(
        inWorktree,
        'topic',
        gh,
        said.add,
        yes: true,
        repoFor: repoFor,
        state: state,
      ),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'run feature-finish from the main checkout',
        ),
      ),
    );
    expect(said, isEmpty);
  });

  test('refuses when the feature PR does not exist', () async {
    gh.prs.clear();

    await expectLater(
      finish(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'feat-topic is not merged into dev yet',
        ),
      ),
    );
  });

  test('with no worktree it still finishes, and runs no worktree remove for '
      'it', () async {
    final Directory origin = Directory.systemTemp.createTempSync(
      'agentctl_origin_',
    );
    addTearDown(() => origin.deleteSync(recursive: true));
    await f.git(<String>['init', '-q', '--bare', origin.path]);
    await f.git(<String>['remote', 'add', 'origin', origin.path]);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
    final List<List<String>> gitCalls = <List<String>>[];
    final RecordingShell shell = RecordingShell(
      passThrough: (String e, List<String> a) {
        if (e == 'git') {
          gitCalls.add(a);
        }
        return e == 'git';
      },
    );
    final Workspace recorded = Workspace(f.dir.path, shell, files: f.ws.files);

    final GateResult r = await featureFinish(
      recorded,
      'topic',
      gh,
      said.add,
      yes: true,
      repoFor: repoFor,
      state: state,
    );

    expect(r.ok, isTrue, reason: r.summary);
    expect(r.summary, 'topic finished');
    expect(gh.events, isEmpty);
    final List<String> ran = <String>[
      for (final List<String> a in gitCalls) a.join(' '),
    ];
    expect(ran.any((String c) => c.contains(' remove ')), isFalse);
    expect(ran, contains(endsWith(' branch -D feat-topic')));
    expect(ran, contains(endsWith(' push origin --delete feat-topic')));
    expect(await branchExists('feat-topic'), isFalse);
  });

  test('refuses an open feature PR and names its URL', () async {
    gh.prs['feat-topic'] = const PullRequest(
      9,
      'https://pr/9',
      'OPEN',
      base: 'dev',
      head: 'feat-topic',
    );

    await expectLater(
      finish(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'feat-topic is not merged into dev yet (https://pr/9)',
        ),
      ),
    );
    expect(gh.events, isEmpty);
  });

  test(
    'without YES prints the plan, deletes nothing and returns not ok',
    () async {
      final GateResult r = await finish(yes: false);

      expect(r.ok, isFalse);
      expect(r.summary, 're-run with YES=1 to do it');
      expect(said, <String>[
        'Finishing topic (u):',
        '  close the chain issues and the feature issue',
        '  delete branches: feat-topic (local and origin)',
        '  remove the worktree $wt',
      ]);
      expect(await branchExists('feat-topic'), isTrue);
      expect(gh.events, isEmpty);
    },
  );

  test('lists the chain branch of each chain in the worktree plan before '
      'the feature branch', () async {
    await addWorktree();

    await finish(yes: false);

    expect(
      said,
      contains(
        '  delete branches: feat-topic--01, feat-topic (local and origin)',
      ),
    );
  });

  test(
    'refuses to delete while the worktree has uncommitted changes',
    () async {
      await addWorktree();
      File(p.join(wt, 'scratch.txt')).writeAsStringSync('scratch\n');

      await expectLater(
        finish(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            allOf(
              contains('has uncommitted changes; commit or discard them first'),
              startsWith(wt),
            ),
          ),
        ),
      );
      expect(await branchExists('feat-topic'), isTrue);
      expect(Directory(wt).existsSync(), isTrue);
    },
  );

  group('chain and feature issues', () {
    late Directory origin;
    late FakeBoard board;

    setUp(() async {
      f.write(
        'docs/specs/topic/requirements.md',
        '---\nstatus: Draft\n---\n# Topic\n\n| | |\n| --- | --- |\n'
            '| **GitHub issue** | [#5](https://github.com/o/r/issues/5) |\n',
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'issue cell']);
      origin = Directory.systemTemp.createTempSync('agentctl_origin_');
      await f.git(<String>['init', '-q', '--bare', origin.path]);
      await f.git(<String>['remote', 'add', 'origin', origin.path]);
      await f.git(<String>['branch', '-f', 'feat-topic', 'HEAD']);
      await f.git(<String>['branch', 'feat-topic--01', 'HEAD']);
      await f.git(<String>[
        'push',
        '-q',
        'origin',
        'feat-topic',
        'feat-topic--01',
      ]);
      await f.git(<String>['worktree', 'add', '-q', '--detach', wt, 'HEAD']);
      board = FakeBoard()..statuses[20] = BoardStatus.ready;
      gh
        ..issues[20] = const Issue(
          20,
          'https://issue/20',
          'OPEN',
          title: '[topic] Chain 01: first',
          milestone: 'M1',
          milestoneNumber: 3,
        )
        ..issues[5] = const Issue(
          5,
          'https://issue/5',
          'OPEN',
          title: 'Topic',
          milestone: 'M1',
          milestoneNumber: 3,
        )
        ..milestones[3] = const Milestone(3, 'M1');
    });
    tearDown(() {
      origin.deleteSync(recursive: true);
    });

    test('closes the chain issue, then the feature issue, moving both cards '
        'to Done', () async {
      final GateResult r = await finish(board: board);

      expect(r.ok, isTrue, reason: r.summary);
      expect(gh.events, <String>['close 20', 'close 5', 'closeMilestone 3']);
      expect(board.events, <String>[
        'ensureReady',
        'setStatus 20 done',
        'setStatus 5 done',
      ]);
      expect(board.statuses[20], BoardStatus.done);
      expect(board.statuses[5], BoardStatus.done);
    });

    test('prints the closed milestone after the branches are gone', () async {
      await finish(board: board);

      expect(said, hasLength(5));
      expect(said.last, '✔ closed milestone "M1": every issue in it is');
    });

    test('a chain issue already closed is not closed again but its card '
        'still moves to Done', () async {
      gh.issues[20] = const Issue(
        20,
        'https://issue/20',
        'CLOSED',
        title: '[topic] Chain 01: first',
        milestone: 'M1',
        milestoneNumber: 3,
      );

      await finish(board: board);

      expect(gh.events, <String>['close 5', 'closeMilestone 3']);
      expect(board.statuses[20], BoardStatus.done);
    });

    test(
      'a chain with no GitHub issue is skipped and gets no card event',
      () async {
        gh.issues.remove(20);
        board.statuses.remove(20);

        await finish(board: board);

        expect(gh.events, <String>['close 5', 'closeMilestone 3']);
        expect(board.statuses.containsKey(20), isFalse);
        expect(board.events, <String>['ensureReady', 'setStatus 5 done']);
      },
    );

    test(
      'keeps the milestone open while another issue in it is open',
      () async {
        gh.issues[30] = const Issue(
          30,
          'https://issue/30',
          'OPEN',
          title: 'Other',
          milestone: 'M1',
          milestoneNumber: 3,
        );

        final GateResult r = await finish(board: board);

        expect(r.ok, isTrue, reason: r.summary);
        expect(gh.events, isNot(contains('closeMilestone 3')));
        expect(said, isNot(contains(startsWith('✔ closed milestone'))));
      },
    );

    test(
      'closes the issues without a board and writes no card events',
      () async {
        await finish();

        expect(gh.events, <String>['close 20', 'close 5', 'closeMilestone 3']);
        expect(board.events, isEmpty);
      },
    );

    test('with uncommitted work in the worktree it closes nothing and moves no '
        'card, and keeps the branches and worktree', () async {
      File(p.join(wt, 'scratch.txt')).writeAsStringSync('scratch\n');

      await expectLater(finish(board: board), throwsA(isA<GateError>()));

      expect(gh.events, isEmpty);
      expect(board.events, isEmpty);
      expect(gh.issues[20]!.open, isTrue);
      expect(gh.issues[5]!.open, isTrue);
      expect(await branchExists('feat-topic'), isTrue);
      expect(await branchExists('feat-topic--01'), isTrue);
      expect(Directory(wt).existsSync(), isTrue);
    });
  });
}
