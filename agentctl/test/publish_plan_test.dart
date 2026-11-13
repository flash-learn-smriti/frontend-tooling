import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/publish_plan.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:test/test.dart';

import '_fixture.dart';
import 'support/chain_run_harness.dart' show chainFixture;
import 'support/fake_board.dart';
import 'support/fake_github.dart';

const _config = AgentctlConfig(
  board: BoardConfig(owner: 'o', number: 1, fields: {}, statuses: {}),
  stepsPerDay: 10,
);

const _requirements = '''
---
status: Draft
---
# Topic

| | |
| --- | --- |
| **Status** | Draft |
| **Last updated** | 2026-01-01 |
| **GitHub issue** | [#5](https://github.com/o/r/issues/5) |
| **PR** | _none yet_ |

<!-- progress:start -->
_Not planned yet._
<!-- progress:end -->
''';

/// Replaces the fixture's plan with one chain per entry: its step count and
/// runner.
void _writePlan(Fixture f, List<(int, String)> chains) {
  Directory('${f.dir.path}/docs/specs/topic/chains/01-first')
      .deleteSync(recursive: true);
  f.write('docs/specs/topic/requirements.md', _requirements);
  f.write('docs/specs/topic/plan.md', plan2);
  for (final (i, (steps, runner)) in chains.indexed) {
    final chain = '${i + 1}'.padLeft(2, '0');
    for (var s = 1; s <= steps; s++) {
      final id = '$chain-${'$s'.padLeft(2, '0')}';
      f.write(
        'docs/specs/topic/chains/$chain-c${i + 1}/$id-s.md',
        stepFile(id: id, extra: 'runner: $runner\n'),
      );
    }
  }
}

void main() {
  late Fixture f;
  late Directory origin;
  late FakeGitHub gh;
  late FakeBoard board;

  setUp(() async {
    (f, origin) = await chainFixture();
    gh = FakeGitHub()
      ..issues[5] = const Issue(
        5,
        'https://github.com/o/r/issues/5',
        'OPEN',
        milestone: 'M1',
        milestoneNumber: 3,
      )
      ..milestones[3] = const Milestone(3, 'M1');
    board = FakeBoard();
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
  });

  Future<GateResult> publish() => publishPlan(
    f.ws,
    'topic',
    gh,
    (_) {},
    board: board,
    config: _config,
    repoFor: repoFor,
    configFiles: IoConfigFiles(f.ws.files),
    clock: const SystemClock(),
  );

  Future<String> published(String path) =>
      f.git(['show', 'origin/feat-topic:$path']);

  Iterable<String> events(String prefix) =>
      gh.events.where((e) => e.startsWith(prefix));

  group('three agent chains', () {
    setUp(() => _writePlan(f, [(10, 'agent'), (8, 'agent'), (5, 'agent')]));

    test('publish-plan moves the card to Ready (A27)', () async {
      final r = await publish();

      expect(r.ok, isTrue, reason: '${r.data}');
      expect(board.statuses[5], BoardStatus.ready);
    });

    test('only the feature issue carries the milestone: no chain '
        'sub-issue or PR gets one (A27)', () async {
      await publish();

      expect(events('setMilestone'), isEmpty);
      expect(gh.issues[5]!.milestoneNumber, 3);
    });

    test('without a milestone nothing gets a milestone (A26)', () async {
      gh.issues[5] = const Issue(5, 'https://github.com/o/r/issues/5', 'OPEN');

      await publish();

      expect(events('setMilestone'), isEmpty);
    });

    test('chain sub-issue 02 is blocked by 01 and 03 by 02 (A41)', () async {
      await publish();

      expect(gh.blockedByLinks, {
        100: {99},
        101: {100},
      });
    });

    test(
      'a second publish-plan adds no duplicate blocked-by links (A41)',
      () async {
        await publish();
        await publish();

        expect(events('addBlockedBy'), [
          'addBlockedBy 100 99',
          'addBlockedBy 101 100',
        ]);
        expect(events('createPr'), hasLength(1));
      },
    );

    test('writes planned_steps 23 and planned_days 3 and sets the board '
        'Estimate to 3 (A44)', () async {
      board.startDates[5] = DateTime.utc(2026, 10, 1);

      await publish();

      final doc = await published('docs/specs/topic/requirements.md');
      expect(doc, contains('planned_steps: 23\n'));
      expect(doc, contains('planned_days: 3\n---'));
      expect(board.fields[5]!['estimate'], 3);
      expect(board.fields[5]!['target'], DateTime.utc(2026, 10, 3));
    });

    test('a card without a Start date starts today', () async {
      await publish();

      final today = DateTime.now();
      final start = board.fields[5]!['start']! as DateTime;
      final target = board.fields[5]!['target']! as DateTime;
      expect(
        (start.year, start.month, start.day),
        (today.year, today.month, today.day),
      );
      expect(target.difference(start).inDays, 2);
    });

    test('chain sub-issues start Ready with the feature\'s Priority and '
        'back-to-back slots in its window', () async {
      board
        ..priorities[5] = 'P0'
        ..startDates[5] = DateTime.utc(2026, 10, 1);

      await publish();

      expect(
        [
          for (final n in [99, 100, 101]) board.statuses[n],
        ],
        [BoardStatus.ready, BoardStatus.ready, BoardStatus.ready],
      );
      expect(board.fields[99], {
        'priority': 'P0',
        'size': 'S',
        'estimate': 1,
        'start': DateTime.utc(2026, 10, 1),
        'target': DateTime.utc(2026, 10, 1),
      });
      expect(board.fields[101]!['start'], DateTime.utc(2026, 10, 2));
      expect(board.fields[101]!['target'], DateTime.utc(2026, 10, 3));
    });

    test('the feature PR is linked to the feature issue and stays off the '
        'board', () async {
      await publish();

      final pr = gh.prs['feat-topic']!;
      expect(pr.linkedIssues, [5]);
      expect(pr.base, 'dev');
      expect(board.statuses.containsKey(pr.number), isFalse);
    });

    test('a board missing Draft stops publish-plan before any GitHub event '
        '(A23)', () async {
      board.options.remove(BoardStatus.draft);
      final before = await f.git(['rev-parse', 'HEAD']);

      await expectLater(publish, throwsA(isA<GateError>()));

      expect(gh.events, isEmpty);
      expect(await f.git(['rev-parse', 'HEAD']), before);
    });
  });

  test('publish-plan refuses a version that is not one step from the '
      'merge-base (A13, A16)', () async {
    await f.git(['push', '-q', 'origin', 'HEAD:dev']);
    f.write('docs/specs/topic/requirements.md', _requirements);
    f.write(
      'docs/specs/topic/plan.md',
      '${plan2.replaceFirst('format: 2', 'format: 3')}'
          '\n## Versions\n\n| Package | From | To | Step |\n'
          '| --- | --- | --- | --- |\n'
          '| demo | 0.1.0 | 0.3.0 | 01-01 |\n',
    );
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', extra: 'version: 0.3.0\n'),
    );
    f.write(
      'packages/demo/pubspec.yaml',
      f.ws
          .read('packages/demo/pubspec.yaml')
          .replaceFirst('version: 0.1.0', 'version: 0.2.0'),
    );
    await f.git(['add', '-A']);
    await f.git(['commit', '-q', '-m', 'deps']);

    final result = await publish();

    expect(result.ok, isFalse);
    expect(result.summary, startsWith('plan-check failed'));
    expect(
      result.data['issues'],
      contains(contains('not one step from 0.1.0')),
    );
    expect(gh.events, isEmpty);
  });

  test('planned_steps counts only agent steps', () async {
    _writePlan(f, [(4, 'agent'), (3, 'human')]);

    await publish();

    final doc = await published('docs/specs/topic/requirements.md');
    expect(doc, contains('planned_steps: 4\n'));
    expect(doc, contains('planned_days: 1\n---'));
  });
}
