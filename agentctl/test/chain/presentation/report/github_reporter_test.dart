import 'dart:io';

import 'package:agentctl/src/config.dart' show BoardStatus;
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/result.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_board.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  group('the board', () {
    late FakeGitHub gh;
    late FakeBoard board;

    setUp(() {
      gh = FakeGitHub()
        ..milestones[3] = const Milestone(3, 'M1')
        ..issues[7] = const Issue(
          7,
          'https://issue/7',
          'OPEN',
          milestone: 'M1',
          milestoneNumber: 3,
        );
      board = FakeBoard();
    });

    /// requirements.md names feature issue #7; with [second], chain 02 is
    /// planned too and, when [secondPr], has a ready PR.
    Future<void> planFor({bool second = false, bool secondPr = false}) async {
      final path = 'docs/specs/topic/requirements.md';
      f.write(
        path,
        f.ws
            .read(path)
            .replaceFirst(
              '| **PR** |',
              '| **GitHub issue** | #7 |\n| **PR** |',
            ),
      );
      if (second) {
        f.write(
          'docs/specs/topic/chains/02-second/02-01-c.md',
          stepFile(id: '02-01'),
        );
      }
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'plan']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      if (secondPr) {
        gh.prs['feat-topic--02'] = const PullRequest(
          9,
          'https://pr/feat-topic--02',
          'OPEN',
          base: 'feat-topic',
        );
      }
    }

    Future<int> runChain01() => chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
      board: board,
    ).run();

    Future<void> preflightOnly() => chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
      board: board,
    ).preflight();

    /// Chain 01's sub-issue #11, as `publish-plan` writes it.
    void chainIssue() => gh.issues[11] = const Issue(
      11,
      'https://issue/11',
      'OPEN',
      title: '[topic] Chain 01: First',
      body: '## Steps\n\n- [ ] [`01-01`](u) a (G1)\n',
    );

    test('preflight links the chain PR to its issue and moves the issue\'s '
        'card to In progress, leaving the PR off the board', () async {
      await planFor();
      chainIssue();
      await preflightOnly();
      final pr = gh.prs['feat-topic--01']!;
      expect(pr.linkedIssues, [11]);
      expect(pr.base, 'feat-topic');
      expect(pr.body, contains('Closes #11'));
      expect(board.statuses[11], BoardStatus.inProgress);
      expect(board.statuses.containsKey(pr.number), isFalse);
    });

    test('preflight moves a PR stranded on the default branch back to its '
        'base', () async {
      await planFor();
      gh.prs['feat-topic--01'] = const PullRequest(
        5,
        'https://pr/5',
        'OPEN',
        isDraft: true,
        base: 'main',
      );
      await preflightOnly();
      expect(gh.prs['feat-topic--01']!.base, 'feat-topic');
    });

    test('wrap-up moves the chain issue to In review, leaves its PR off the '
        'board and ticks every step in the issue', () async {
      await planFor();
      chainIssue();
      expect(await runChain01(), 0);
      expect(board.statuses[11], BoardStatus.inReview);
      expect(
        board.statuses.containsKey(gh.prs['feat-topic--01']!.number),
        isFalse,
      );
      expect(gh.issues[11]!.body, contains('- [x] [`01-01`]'));
    });

    test('the chain PR names the feature PR it rolls up into', () async {
      await planFor();
      gh.prs['feat-topic'] = const PullRequest(
        20,
        'https://pr/feat-topic',
        'OPEN',
        isDraft: true,
        base: 'dev',
      );
      await preflightOnly();
      expect(
        gh.prs['feat-topic--01']!.body,
        contains('Targets `feat-topic` · feature PR #20'),
      );
    });

    test(
      "preflight leaves the chain PR out of the feature's milestone (A28)",
      () async {
        await planFor();
        await preflightOnly();
        expect(gh.events.where((e) => e.startsWith('setMilestone')), isEmpty);
      },
    );

    test('preflight moves the card to In progress (A28)', () async {
      await planFor();
      await preflightOnly();
      expect(board.statuses[7], BoardStatus.inProgress);
    });

    test('wrap-up leaves the card In progress while another chain is not ready (A29)', () async {
      await planFor(second: true);
      expect(await runChain01(), 0);
      expect(board.statuses[7], BoardStatus.inProgress);
      expect(board.events, isNot(contains('setStatus 7 inReview')));
    });

    test(
      "the last chain's wrap-up moves the card to In review (A29)",
      () async {
        await planFor(second: true, secondPr: true);
        expect(await runChain01(), 0);
        expect(board.statuses[7], BoardStatus.inReview);
      },
    );

    /// The draft feature PR into dev, as `publish-plan` opens it.
    void featurePr() => gh.prs['feat-topic'] = const PullRequest(
      20,
      'https://pr/feat-topic',
      'OPEN',
      isDraft: true,
      base: 'dev',
    );

    test("the last chain's wrap-up marks the feature PR ready, the bottom of the stack", () async {
      await planFor(second: true, secondPr: true);
      featurePr();
      expect(await runChain01(), 0);
      expect(gh.events, contains('ready 20'));
      expect(gh.prs['feat-topic']!.ready, isTrue);
    });

    test(
      'wrap-up leaves the feature PR a draft while another chain is not ready',
      () async {
        await planFor(second: true);
        featurePr();
        expect(await runChain01(), 0);
        expect(gh.events, isNot(contains('ready 20')));
        expect(gh.prs['feat-topic']!.isDraft, isTrue);
      },
    );

    group('actuals', () {
      /// requirements.md frontmatter as `publish-plan` and `feature-start`
      /// leave it.
      void planned() {
        const path = 'docs/specs/topic/requirements.md';
        f.write(
          path,
          f.ws
              .read(path)
              .replaceFirst(
                'status: Draft\n',
                'status: Draft\nestimate_steps: 20\nestimate_days: 3\n'
                    'planned_steps: 25\nplanned_days: 3\n',
              ),
        );
      }

      Future<int> runIn(Duration later) => chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: gh,
        board: board,
        now: () => DateTime.now().toUtc().add(later),
      ).run();

      test('the In-review wrap-up writes actual_days and steps_per_day_actual and comments on the feature issue (A45)', () async {
        planned();
        await planFor(second: true, secondPr: true);
        expect(await runIn(const Duration(hours: 60)), 0);
        expect(
          f.ws.read('docs/specs/topic/requirements.md'),
          allOf(
            contains('actual_days: 2.5'),
            contains('steps_per_day_actual: 10.0'),
          ),
        );
        expect(
          await f.git(['show', '--stat', '--format=', 'HEAD~0']),
          contains('requirements.md'),
        );
        expect(gh.issueComments[7], hasLength(1));
        expect(
          gh.issueComments[7]!.single,
          contains('Speed: 0.5 days ahead of plan'),
        );
        expect(gh.issueComments[7]!.single, contains('Scope: +5 steps'));
      });

      test('without a start commit the wrap-up writes no actuals', () async {
        planned();
        await planFor(second: true, secondPr: true);
        // A branch that already has a commit gets no chain start commit.
        await f.git(['switch', '-q', '-c', 'feat-topic--01']);
        f.write('early.txt', 'x\n');
        await f.git(['add', '.']);
        await f.git(['commit', '-q', '-m', 'early work']);
        await f.git(['push', '-q', '-u', 'origin', 'feat-topic--01']);
        await f.git(['switch', '-q', 'feat-topic']);
        expect(await runIn(const Duration(hours: 60)), 0);
        expect(
          f.ws.read('docs/specs/topic/requirements.md'),
          isNot(contains('actual_days')),
        );
        expect(gh.issueComments, isEmpty);
      });
    });

    test('a run without a board makes no board calls', () async {
      await planFor();
      expect(
        await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: gh,
        ).run(),
        0,
      );
      expect(board.events, isEmpty);
      expect(board.statuses, isEmpty);
    });

    test(
      'a board missing Draft stops preflight before any GitHub write (A23)',
      () async {
        await planFor();
        board.options.remove(BoardStatus.draft);
        await expectLater(preflightOnly(), throwsA(isA<GateError>()));
        expect(gh.events, isEmpty);
        expect(board.statuses, isEmpty);
        expect(await f.git(['branch', '--list', 'feat-topic--01']), isEmpty);
      },
    );
  });
}
