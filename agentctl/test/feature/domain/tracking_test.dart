import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart' show chainFixture;
import '../../support/fake_board.dart';
import '../../support/fake_github.dart';

const _config = AgentctlConfig(
  board: BoardConfig(owner: 'o', number: 1, fields: {}, statuses: {}),
  stepsPerDay: 10,
);

void main() {
  group('linkPr', () {
    late FakeGitHub gh;

    PullRequest open({String body = 'Closes #8', bool draft = true}) =>
        gh.prs['feat-topic--01'] = PullRequest(
          1,
          'https://pr/1',
          'OPEN',
          isDraft: draft,
          base: 'feat-topic',
          body: body,
        );

    setUp(() => gh = FakeGitHub());

    test('retargets to the default branch and back, which links the '
        'issue', () async {
      expect(await linkPr(gh, open(), 8), isTrue);

      expect(gh.events, ['retarget 1 main', 'retarget 1 feat-topic']);
      expect(gh.prs['feat-topic--01']!.linkedIssues, [8]);
      expect(gh.prs['feat-topic--01']!.base, 'feat-topic');
    });

    test('appends the closing keyword a body lacks', () async {
      await linkPr(gh, open(body: 'Chain 01'), 8);

      expect(gh.prs['feat-topic--01']!.body, 'Chain 01\n\nCloses #8\n');
      expect(gh.prs['feat-topic--01']!.linkedIssues, [8]);
    });

    test('leaves the PR on [base] when given', () async {
      await linkPr(gh, open(), 8, base: 'feat-topic--00');

      expect(gh.prs['feat-topic--01']!.base, 'feat-topic--00');
    });

    test('does nothing to a linked, merged or closed PR', () async {
      final pr = open();
      for (final p in [
        PullRequest(1, 'u', 'OPEN', base: 'b', linkedIssues: const [8]),
        PullRequest(1, 'u', 'MERGED', base: 'b'),
        PullRequest(1, 'u', 'CLOSED', base: 'b'),
      ]) {
        expect(await linkPr(gh, p, 8), isFalse);
      }
      expect(gh.events, isEmpty);
      expect(pr.linkedIssues, isEmpty);
    });

    test('refuses a PR whose home is the default branch', () async {
      await expectLater(
        linkPr(gh, open(), 8, base: 'main'),
        throwsA(isA<GateError>()),
      );
    });
  });

  test('hasClosingKeyword reads close, fix and resolve forms', () {
    expect(hasClosingKeyword('Closes #8', 8), isTrue);
    expect(hasClosingKeyword('fixed #8.', 8), isTrue);
    expect(hasClosingKeyword('Resolves #8', 8), isTrue);
    expect(hasClosingKeyword('Closes #80', 8), isFalse);
    expect(hasClosingKeyword('part of #8', 8), isFalse);
  });

  test('chainStatus follows the PR', () {
    PullRequest pr(String state, {bool draft = false}) =>
        PullRequest(1, 'u', state, isDraft: draft);
    expect(chainStatus(null), BoardStatus.ready);
    expect(chainStatus(null, issueOpen: false), BoardStatus.done);
    expect(chainStatus(pr('OPEN', draft: true)), BoardStatus.inProgress);
    expect(chainStatus(pr('OPEN')), BoardStatus.inReview);
    expect(chainStatus(pr('MERGED')), BoardStatus.done);
    expect(chainStatus(pr('CLOSED')), BoardStatus.ready);
  });

  test('scheduleChains lays chains of 10, 8 and 5 steps inside the '
      "feature's three days", () {
    final start = DateTime.utc(2026, 10, 1);

    final slots = scheduleChains([10, 8, 5], start, 10);

    expect(
      [for (final s in slots) (s.start.day, s.target.day, s.days)],
      [(1, 1, 1), (2, 2, 1), (2, 3, 2)],
    );
    expect([for (final s in slots) s.size], ['S', 'S', 'XS']);
    expect(scheduleChains([25], start, 10).single.size, 'L');
  });

  test('tickSteps ticks exactly the done steps', () {
    const body =
        '## Steps\n\n'
        '- [ ] [`01-01`](u) a (G1)\n'
        '- [x] [`01-02`](u) b (G1)\n'
        '- [ ] [`01-03`](u) c (G1)\n'
        '- [ ] not a step\n';

    expect(
      tickSteps(body, {'01-01', '01-03'}),
      '## Steps\n\n'
      '- [x] [`01-01`](u) a (G1)\n'
      '- [ ] [`01-02`](u) b (G1)\n'
      '- [x] [`01-03`](u) c (G1)\n'
      '- [ ] not a step\n',
    );
  });

  group('closeMilestoneIfDone', () {
    late FakeGitHub gh;

    setUp(() {
      gh = FakeGitHub()..milestones[3] = const Milestone(3, 'M1');
      gh.issues[5] = const Issue(5, 'u', 'CLOSED', milestone: 'M1');
    });

    test('closes it once every issue is closed', () async {
      expect(await closeMilestoneIfDone(gh, 'M1'), isTrue);
      expect(gh.milestones[3]!.open, isFalse);
    });

    test('keeps it open while an issue is open', () async {
      gh.issues[6] = const Issue(6, 'u', 'OPEN', milestone: 'M1');

      expect(await closeMilestoneIfDone(gh, 'M1'), isFalse);
      expect(gh.events, isEmpty);
    });

    test('ignores a missing or untitled milestone', () async {
      expect(await closeMilestoneIfDone(gh, null), isFalse);
      expect(await closeMilestoneIfDone(gh, 'M9'), isFalse);
    });
  });

  group('gh-sync', () {
    late Fixture f;
    late Directory origin;
    late FakeGitHub gh;
    late FakeBoard board;

    /// Feature issue #7 in milestone M1 with Priority P1 and Start Oct 1;
    /// chain issues #11 and #12; chain 01 has a done step 01-01 on its
    /// pushed branch and a ready, unlinked PR #1; chain 02 has no PR.
    setUp(() async {
      (f, origin) = await chainFixture();
      const path = 'docs/specs/topic/requirements.md';
      f.write(
        path,
        f.ws
            .read(path)
            .replaceFirst(
              '| **PR** |',
              '| **GitHub issue** | #7 |\n| **PR** |',
            ),
      );
      f.write(
        'docs/specs/topic/chains/02-second/02-01-c.md',
        stepFile(id: '02-01'),
      );
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'plan']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      await f.git(['switch', '-q', '-c', 'feat-topic--01']);
      f.write('one.txt', 'one\n');
      await f.git(['add', '.']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'feat: step one\n\nAgent-Topic: topic\nAgent-Chain: 01\n'
            'Agent-Step: 01-01\nAgent-Phase: done',
      ]);
      await f.git(['push', '-q', '-u', 'origin', 'feat-topic--01']);
      await f.git(['switch', '-q', 'feat-topic']);

      gh = FakeGitHub()
        ..milestones[3] = const Milestone(3, 'M1')
        ..issues[7] = const Issue(
          7,
          'u',
          'OPEN',
          milestone: 'M1',
          milestoneNumber: 3,
        )
        ..issues[11] = const Issue(
          11,
          'u',
          'OPEN',
          title: '[topic] Chain 01: First',
          body: '- [ ] [`01-01`](u) a (G1)\n',
        )
        ..issues[12] = const Issue(
          12,
          'u',
          'OPEN',
          title: '[topic] Chain 02: Second',
        )
        ..prs['feat-topic--01'] = const PullRequest(
          1,
          'https://pr/1',
          'OPEN',
          base: 'feat-topic',
          body: 'Closes #11',
        )
        ..prs['feat-topic'] = const PullRequest(
          20,
          'https://pr/20',
          'OPEN',
          isDraft: true,
          base: 'dev',
          body: 'Closes #7',
        );
      board = FakeBoard()
        ..statuses[7] = BoardStatus.inProgress
        ..priorities[7] = 'P1'
        ..startDates[7] = DateTime.utc(2026, 10, 1);
    });
    tearDown(() {
      f.dispose();
      origin.deleteSync(recursive: true);
    });

    Future<GateResult> sync() => ghSync(
      f.ws,
      'topic',
      gh,
      (_) {},
      board: board,
      config: _config,
      repoFor: repoFor,
      clock: const SystemClock(),
    );

    test('links, nests and blocks every chain', () async {
      final r = await sync();

      expect(r.ok, isTrue);
      expect(gh.subIssues[7], {11, 12});
      expect(gh.blockedByLinks, {
        12: {11},
      });
      expect(gh.prs['feat-topic--01']!.linkedIssues, [11]);
      expect(gh.prs['feat-topic--01']!.base, 'feat-topic');
      expect(gh.prs['feat-topic']!.linkedIssues, [7]);
    });

    test('keeps chain issues and every PR out of the milestone', () async {
      await sync();

      expect(gh.issues[11]!.milestoneNumber, isNull);
      expect(gh.issues[12]!.milestoneNumber, isNull);
      expect(gh.events.where((e) => e.startsWith('setMilestone')), isEmpty);
    });

    test('puts chain issues on the board at their PR\'s status and leaves '
        'every PR off it', () async {
      await sync();

      expect(board.statuses[11], BoardStatus.inReview);
      expect(board.statuses[12], BoardStatus.ready);
      expect(board.statuses.containsKey(1), isFalse);
      expect(board.statuses.containsKey(20), isFalse);
    });

    test(
      'gives chain issues the feature\'s Priority and their own slot',
      () async {
        await sync();

        expect(board.fields[11], {
          'priority': 'P1',
          'size': 'XS',
          'estimate': 1,
          'start': DateTime.utc(2026, 10, 1),
          'target': DateTime.utc(2026, 10, 1),
        });
        expect(board.fields[12]!['priority'], 'P1');
      },
    );

    test('ticks the done steps in the chain issue', () async {
      await sync();

      expect(gh.issues[11]!.body, '- [x] [`01-01`](u) a (G1)\n');
    });

    test('a second run changes nothing', () async {
      await sync();
      final events = gh.events.length;
      final boardEvents = board.events
          .where((e) => e.startsWith('setStatus'))
          .length;

      final r = await sync();

      expect(r.summary, 'GitHub is in sync');
      expect(gh.events.skip(events), isEmpty);
      expect(
        board.events.where((e) => e.startsWith('setStatus')).length,
        boardEvents,
      );
    });

    test('creates the issue a chain lacks, as a sub-issue blocked by the '
        'chain before it', () async {
      gh.issues.remove(12);

      final r = await sync();

      expect(gh.events, contains('issue [topic] Chain 02: Second'));
      final created = gh.issues.values.singleWhere(
        (i) => i.title == '[topic] Chain 02: Second',
      );
      expect(created.body, contains('[`02-01`]'));
      expect(gh.subIssues[7], contains(created.number));
      expect(gh.blockedByLinks[created.number], {11});
      expect(r.summary, contains('chain 02: created #${created.number}'));
    });

    test('ticks every step of a chain whose PR is ready', () async {
      gh
        ..issues[12] = const Issue(
          12,
          'u',
          'OPEN',
          title: '[topic] Chain 02: Second',
          body: '- [ ] [`02-01`](u) c (G2)\n',
        )
        ..prs['feat-topic--02'] = const PullRequest(
          2,
          'https://pr/2',
          'OPEN',
          base: 'feat-topic--01',
          body: 'Closes #12',
        );

      await sync();

      expect(gh.issues[12]!.body, '- [x] [`02-01`](u) c (G2)\n');
    });

    test("rewrites the feature PR's chain list from the plan", () async {
      await sync();

      expect(
        gh.prs['feat-topic']!.body,
        allOf(
          contains('- [ ] 01 First — https://pr/1 (ready for review)'),
          contains('- [ ] 02 Second — not started'),
        ),
      );
    });

    test("links before it sets the issue's card, so the board's link "
        'workflow cannot leave it In progress', () async {
      gh.onLink = (_, issue) => board.statuses[issue] = BoardStatus.inProgress;

      await sync();

      expect(board.statuses[11], BoardStatus.inReview);
    });

    test('names a merged PR it cannot link', () async {
      gh.prs['feat-topic--01'] = const PullRequest(
        1,
        'https://pr/1',
        'MERGED',
        base: 'feat-topic',
      );

      final r = await sync();

      expect(r.summary, contains('https://pr/1 is merged and unlinked'));
      expect(board.statuses[11], BoardStatus.done);
    });
  });
}
