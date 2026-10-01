import 'package:agentctl/src/config.dart';
import 'package:agentctl/src/orchestrator/feature.dart';
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/lifecycle.dart';
import 'package:test/test.dart';

import '_fake_board.dart';
import '_fake_github.dart';
import '_fixture.dart';

void main() {
  late Fixture f;
  late FakeGitHub gh;

  setUp(() async {
    f = await Fixture.create();
    gh = FakeGitHub()
      ..issues[7] = const Issue(7, '', 'OPEN')
      ..issues[8] = const Issue(8, '', 'OPEN')
      ..issues[9] = const Issue(9, '', 'CLOSED');
  });
  tearDown(() => f.dispose());

  group('feature-start blockers', () {
    Future<String> worktrees() => f.git(['worktree', 'list']);

    test('refuses while the issue is blocked by an open issue and creates no '
        'worktree (A24)', () async {
      gh.blockedByLinks[5] = {7};
      final before = await worktrees();

      final r = await featureStart(f.ws, 'topic', '5', '/sdk', (_) {}, gh: gh);

      expect(r.ok, isFalse);
      expect(r.summary, contains('feature #5 is blocked by open #7'));
      expect(r.summary, contains('FORCE=1'));
      expect(await worktrees(), before);
    });

    test('the refusal lists every open blocker (A24)', () async {
      gh.blockedByLinks[5] = {7, 8, 9};

      final r = await featureStart(f.ws, 'topic', '5', '/sdk', (_) {}, gh: gh);

      expect(r.ok, isFalse);
      expect(r.summary, contains('#7, #8'));
      expect(r.summary, isNot(contains('#9')));
    });

    test('closed blockers do not block', () async {
      gh.blockedByLinks[5] = {9};

      expect(await openBlockers(gh, 5), isEmpty);
      expect(await checkBlockers(gh, 5, force: false), isNull);
    });

    test('FORCE proceeds past open blockers and reports them (A24)', () async {
      gh.blockedByLinks[5] = {7, 8};

      expect(await checkBlockers(gh, 5, force: true), isNull);
      expect([for (final i in await openBlockers(gh, 5)) i.number], [7, 8]);
    });
  });

  group('feature-start from the issue', () {
    const requirements = '''
---
topic: t
status: Draft
---
# T

| | |
| --- | --- |
| **GitHub issue** | [#5](u) |
| **Milestone** | — |
| **Branch** | `feat-t` |

## Overview

<!-- The problem, who has it, and why now. -->

## Functional requirements
''';
    const brief = 'Students can browse decks.';
    const marker = '<!-- agentctl:estimate steps=12 days=2 -->';

    void issue5({String? milestone}) {
      gh.issues[5] = Issue(
        5,
        'https://github.com/o/r/issues/5',
        'OPEN',
        body: '$brief\n\n$marker\n',
        milestone: milestone,
        milestoneNumber: milestone == null ? null : 3,
      );
      if (milestone != null) gh.milestones[3] = Milestone(3, milestone);
    }

    Future<String> applied({
      String? milestone = 'M1',
      List<int> forced = const [],
      String doc = requirements,
    }) async {
      issue5(milestone: milestone);
      return applyStartInfo(
        doc,
        await readStartInfo(gh, 5, forcedPast: forced),
      );
    }

    test(
      'Overview holds the issue brief without the estimate marker (A25)',
      () async {
        final out = await applied();

        expect(
          out,
          contains(
            '## Overview\n\n<!-- The problem, who has it, and why now. -->\n\n'
            '$brief\n\n## Functional requirements',
          ),
        );
        expect(out, isNot(contains('agentctl:estimate')));
      },
    );

    test('an Overview the user already filled in is left alone', () async {
      final doc = requirements.replaceFirst(
        '<!-- The problem, who has it, and why now. -->',
        'My own text.',
      );

      final out = await applied(doc: doc);

      expect(out, contains('My own text.'));
      expect(out, isNot(contains(brief)));
    });

    test("the Milestone row links the issue's milestone (A25)", () async {
      expect(
        await applied(),
        contains(
          '| **Milestone** | [M1](https://github.com/o/r/milestone/3) |',
        ),
      );
    });

    test(
      'the Milestone row reads a dash when the issue has no milestone (A26)',
      () async {
        final out = await applied(milestone: null);

        expect(out, contains('| **Milestone** | — |'));
        expect(out, isNot(contains('/milestone/')));
      },
    );

    test("estimate_steps and estimate_days come from the issue's estimate "
        'marker', () async {
      final out = await applied();

      expect(out, contains('---\ntopic: t\nstatus: Draft\n'));
      expect(out, contains('estimate_steps: 12\n'));
      expect(out, contains('estimate_days: 2\n---'));
    });

    test(
      'a forced start writes a Forced start row naming each blocker (A24)',
      () async {
        final out = await applied(forced: [7, 8]);

        expect(
          out,
          contains(
            '| **Milestone** | [M1](https://github.com/o/r/milestone/3) |\n'
            '| **Forced start** | forced past #7, #8 |\n',
          ),
        );
      },
    );

    test('startOnBoard moves the card to Draft (A25)', () async {
      final board = FakeBoard();

      await startOnBoard(board, 5);

      expect(board.statuses[5], BoardStatus.draft);
      expect(board.events, ['ensureReady', 'setStatus 5 draft']);
      await startOnBoard(null, 5);
    });

    test('finishOnBoard moves the card to Done (A30)', () async {
      final board = FakeBoard();

      await finishOnBoard(board, 5);

      expect(board.statuses[5], BoardStatus.done);
      expect(board.events, ['ensureReady', 'setStatus 5 done']);
      await finishOnBoard(null, 5);
    });
  });
}
