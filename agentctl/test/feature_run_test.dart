import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart'
    show BoardStatus;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '_fixture.dart';
import 'support/fake_board.dart';
import 'support/fake_github.dart';

void main() {
  late Fixture f;
  late FakeGitHub gh;
  late FakeBoard board;
  late List<int> ran;
  late List<String> said;

  void pr(int chain, String state, {bool draft = false}) {
    final tag = chain.toString().padLeft(2, '0');
    gh.prs['feat-topic--$tag'] = PullRequest(
      chain,
      'https://pr/$chain',
      state,
      isDraft: draft,
    );
  }

  /// With [finishes], a chain that exits 0 leaves its PR ready, as a wrap-up
  /// does.
  Future<int> run({Map<int, int> codes = const {}, bool finishes = false}) =>
      featureRun(
        f.ws,
        'topic',
        gh: gh,
        board: board,
        say: said.add,
        runChain: (n) async {
          ran.add(n);
          final rc = codes[n] ?? 0;
          if (finishes && rc == 0) pr(n, 'OPEN');
          return rc;
        },
      );

  /// requirements.md names feature issue #7, and `publish-plan`'s feature PR
  /// into dev is open, a draft unless [draft] is false.
  void feature({bool draft = true, String frontmatter = ''}) {
    const path = 'docs/specs/topic/requirements.md';
    f.write(
      path,
      f.ws
          .read(path)
          .replaceFirst('status: Draft\n', 'status: Draft\n$frontmatter')
          .replaceFirst('| **PR** |', '| **GitHub issue** | #7 |\n| **PR** |'),
    );
    gh.prs['feat-topic'] = PullRequest(
      20,
      'https://pr/feat-topic',
      'OPEN',
      isDraft: draft,
      base: 'dev',
    );
  }

  setUp(() async {
    f = await Fixture.create();
    gh = FakeGitHub();
    board = FakeBoard();
    ran = [];
    said = [];
    for (final (n, name) in [(2, 'second'), (3, 'third')]) {
      f.write(
        'docs/specs/topic/chains/0$n-$name/0$n-01-c.md',
        stepFile(id: '0$n-01'),
      );
    }
  });
  tearDown(() => f.dispose());

  test(
    'runs every chain that is not ready or merged, in order (A15)',
    () async {
      expect(await run(), 0);
      expect(ran, [1, 2, 3]);
    },
  );

  test(
    'stops at the first failing chain and never starts the next (A15)',
    () async {
      expect(await run(codes: {2: 1}), 1);
      expect(ran, [1, 2]);
    },
  );

  test('re-running starts again at the first unfinished chain (A15)', () async {
    pr(1, 'MERGED');
    pr(2, 'OPEN', draft: true);
    expect(await run(), 0);
    expect(ran, [2, 3]);

    ran.clear();
    pr(2, 'OPEN');
    expect(await run(), 0);
    expect(ran, [3]);
  });

  test(
    'returns 0 and runs nothing when every chain is ready or merged (A16)',
    () async {
      pr(1, 'MERGED');
      pr(2, 'OPEN');
      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(ran, isEmpty);
    },
  );

  test('stops at an unfinished human chain, naming it', () async {
    f.write(
      'docs/specs/topic/chains/02-second/02-01-c.md',
      stepFile(id: '02-01', extra: 'runner: human\n'),
    );
    expect(await run(), 1);
    expect(ran, [1]);
    expect(said, ['chain 02 is run by hand — finish it, then re-run']);
  });

  group('an infrastructure exit (3)', () {
    Future<int> runWith(List<int> codes) => featureRun(
      f.ws,
      'topic',
      gh: gh,
      board: board,
      say: said.add,
      runChain: (n) async {
        ran.add(n);
        final rc = codes.isEmpty ? 0 : codes.removeAt(0);
        if (rc == 0) pr(n, 'OPEN');
        return rc;
      },
    );

    test('is retried once, and the run goes on when that works', () async {
      expect(await runWith([3, 0]), 0);
      expect(ran, [1, 1, 2, 3]);
    });

    test('stops when the retry ends in 3 as well', () async {
      expect(await runWith([3, 3]), 3);
      expect(ran, [1, 1]);
    });

    test('is not retried when the retry ends in a halt', () async {
      expect(await runWith([3, 1]), 1);
      expect(ran, [1, 1]);
    });

    test('is retried once per chain, not once per run', () async {
      expect(await runWith([3, 0, 3, 0, 0]), 0);
      expect(ran, [1, 1, 2, 2, 3]);
    });
  });

  test('passes a restart code through unchanged', () async {
    expect(await run(codes: {1: 75}), 75);
    expect(ran, [1]);
  });

  group('the feature PR, the bottom of the stack', () {
    test('turns ready once every chain is ready or merged', () async {
      feature();
      pr(1, 'MERGED');
      pr(2, 'OPEN');
      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(gh.events, contains('ready 20'));
      expect(gh.prs['feat-topic']!.ready, isTrue);
      expect(board.statuses[7], BoardStatus.inReview);
      expect(said, contains('✔ every chain is ready: https://pr/feat-topic'));
    });

    test('turns ready after the run finishes the last chain', () async {
      feature();
      expect(await run(finishes: true), 0);
      expect(ran, [1, 2, 3]);
      expect(gh.prs['feat-topic']!.ready, isTrue);
      expect(board.statuses[7], BoardStatus.inReview);
    });

    test('turns ready once a hand-run last chain is finished', () async {
      f.write(
        'docs/specs/topic/chains/03-third/03-01-c.md',
        stepFile(id: '03-01', extra: 'runner: human\n'),
      );
      feature();
      pr(1, 'OPEN');
      pr(2, 'OPEN');
      expect(await run(), 1);
      expect(gh.prs['feat-topic']!.isDraft, isTrue);

      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(gh.prs['feat-topic']!.ready, isTrue);
    });

    test('stays a draft when a chain fails', () async {
      feature();
      expect(await run(codes: {2: 1}, finishes: true), 1);
      expect(gh.events, isNot(contains('ready 20')));
      expect(board.events, isEmpty);
    });

    test(
      'stays a draft while a chain run without a wrap-up is not ready',
      () async {
        // runChain exits 0 but leaves chain 03's PR a draft.
        feature();
        pr(1, 'OPEN');
        pr(2, 'OPEN');
        pr(3, 'OPEN', draft: true);
        expect(await run(), 0);
        expect(gh.prs['feat-topic']!.isDraft, isTrue);
        expect(board.events, isEmpty);
      },
    );

    test('an already ready one is left alone: no card move, no second drift report', () async {
      feature(
        draft: false,
        frontmatter:
            'planned_steps: 25\nplanned_days: 3\nactual_days: 2.5\n'
            'steps_per_day_actual: 10.0\n',
      );
      pr(1, 'OPEN');
      pr(2, 'OPEN');
      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(gh.events, isNot(contains('ready 20')));
      expect(board.events, isEmpty);
      expect(gh.issueComments, isEmpty);
    });

    test('posts the drift report when the actuals are recorded', () async {
      feature(
        frontmatter:
            'estimate_steps: 20\nplanned_steps: 25\nplanned_days: 3\n'
            'actual_days: 2.5\nsteps_per_day_actual: 10.0\n',
      );
      pr(1, 'OPEN');
      pr(2, 'OPEN');
      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(gh.issueComments[7], hasLength(1));
      expect(gh.issueComments[7]!.single, contains('Scope: +5 steps'));
    });

    test('without actuals it posts no drift report', () async {
      feature();
      pr(1, 'OPEN');
      pr(2, 'OPEN');
      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(gh.issueComments, isEmpty);
    });

    test('a closed feature PR is never marked ready', () async {
      feature();
      gh.prs['feat-topic'] = const PullRequest(
        20,
        'https://pr/feat-topic',
        'CLOSED',
        isDraft: true,
        base: 'dev',
      );
      pr(1, 'OPEN');
      pr(2, 'OPEN');
      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(gh.events, isNot(contains('ready 20')));
    });

    test(
      'asks GitHub for the chain PRs once per phase, never one by one',
      () async {
        expect(await run(finishes: true), 0);

        expect(ran, [1, 2, 3]);
        expect(gh.calls.where((c) => c == 'findPrs'), hasLength(2));
        expect(gh.calls, isNot(contains('findPr')));
      },
    );

    test(
      'everyChainReady is one query however many chains there are',
      () async {
        pr(1, 'OPEN');
        pr(2, 'MERGED');
        pr(3, 'OPEN', draft: true);

        expect(
          await everyChainReady(gh, Plan.load(f.ws, 'topic'), except: 3),
          isTrue,
        );
        expect(
          await everyChainReady(gh, Plan.load(f.ws, 'topic'), except: 0),
          isFalse,
        );
        expect(gh.calls, ['findPrs', 'findPrs']);
      },
    );

    test(
      'without a feature PR or a board, the run still ends cleanly',
      () async {
        pr(1, 'OPEN');
        pr(2, 'OPEN');
        pr(3, 'OPEN');
        expect(
          await featureRun(f.ws, 'topic', gh: gh, runChain: (n) async => 0),
          0,
        );
        expect(gh.events, isEmpty);
      },
    );
  });
}
