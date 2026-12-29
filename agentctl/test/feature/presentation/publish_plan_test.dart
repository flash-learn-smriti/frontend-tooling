import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/publish_plan.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart' show chainFixture;
import '../../support/fake_board.dart';
import '../../support/fake_clock.dart';
import '../../support/fake_github.dart';

const AgentctlConfig _kConfig = AgentctlConfig(
  board: BoardConfig(
    owner: 'o',
    number: 1,
    fields: <String, String>{},
    statuses: <BoardStatus, String>{},
  ),
  stepsPerDay: 10,
);

const String _kRequirements = '''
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

void _writePlan(Fixture f, List<(int, String)> chains) {
  Directory('${f.dir.path}/docs/specs/topic/chains/01-first')
      .deleteSync(recursive: true);
  f
    ..write('docs/specs/topic/requirements.md', _kRequirements)
    ..write('docs/specs/topic/plan.md', kPlan2);
  for (final (int i, (int steps, String runner)) in chains.indexed) {
    final String chain = '${i + 1}'.padLeft(2, '0');
    for (int s = 1; s <= steps; s++) {
      final String id = '$chain-${'$s'.padLeft(2, '0')}';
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

  Future<GateResult> publish({
    Clock clock = const SystemClock(),
    void Function(String line)? say,
  }) => publishPlan(
    f.ws,
    'topic',
    gh,
    say ?? (_) {},
    board: board,
    config: _kConfig,
    repoFor: repoFor,
    configFiles: IoConfigFiles(f.ws.files),
    clock: clock,
  );

  Future<String> published(String path) =>
      f.git(<String>['show', 'origin/feat-topic:$path']);

  Iterable<String> events(String prefix) =>
      gh.events.where((String e) => e.startsWith(prefix));

  group('three agent chains', () {
    setUp(
      () => _writePlan(f, <(int, String)>[
        (10, 'agent'),
        (8, 'agent'),
        (5, 'agent'),
      ]),
    );

    test('publish-plan moves the card to Ready (A27)', () async {
      final GateResult r = await publish();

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

      expect(gh.blockedByLinks, <int, Set<int>>{
        100: <int>{99},
        101: <int>{100},
      });
    });

    test(
      'a second publish-plan adds no duplicate blocked-by links (A41)',
      () async {
        await publish();
        await publish();

        expect(events('addBlockedBy'), <String>[
          'addBlockedBy 100 99',
          'addBlockedBy 101 100',
        ]);
        expect(events('createPr'), hasLength(1));
      },
    );

    test('writes planned_steps 23 and planned_days 3 and sets the board '
        'Estimate to 3 (A44)', () async {
      board.startDates[5] = DateTime.utc(2026, 10);

      await publish();

      final String doc = await published('docs/specs/topic/requirements.md');
      expect(doc, contains('planned_steps: 23\n'));
      expect(doc, contains('planned_days: 3\n---'));
      expect(board.fields[5]!['estimate'], 3);
      expect(board.fields[5]!['target'], DateTime.utc(2026, 10, 3));
    });

    test('a card without a Start date starts today', () async {
      await publish(clock: FakeClock(start: DateTime.utc(2026, 10)));

      final DateTime start = board.fields[5]!['start']! as DateTime;
      final DateTime target = board.fields[5]!['target']! as DateTime;
      expect(start, DateTime.utc(2026, 10));
      expect(target, DateTime.utc(2026, 10, 3));
    });

    test("chain sub-issues start Ready with the feature's Priority and "
        'back-to-back slots in its window', () async {
      board
        ..priorities[5] = 'P0'
        ..startDates[5] = DateTime.utc(2026, 10);

      await publish();

      expect(
        <BoardStatus?>[
          for (final int n in <int>[99, 100, 101]) board.statuses[n],
        ],
        <BoardStatus>[BoardStatus.ready, BoardStatus.ready, BoardStatus.ready],
      );
      expect(board.fields[99], <String, Object>{
        'priority': 'P0',
        'size': 'S',
        'estimate': 1,
        'start': DateTime.utc(2026, 10),
        'target': DateTime.utc(2026, 10),
      });
      expect(board.fields[101]!['start'], DateTime.utc(2026, 10, 2));
      expect(board.fields[101]!['target'], DateTime.utc(2026, 10, 3));
    });

    test('the feature PR is linked to the feature issue and stays off the '
        'board', () async {
      await publish();

      final PullRequest pr = gh.prs['feat-topic']!;
      expect(pr.linkedIssues, <int>[5]);
      expect(pr.base, 'dev');
      expect(board.statuses.containsKey(pr.number), isFalse);
    });

    test('a board missing Draft stops publish-plan before any GitHub event '
        '(A23)', () async {
      board.options.remove(BoardStatus.draft);
      final String before = await f.git(<String>['rev-parse', 'HEAD']);

      await expectLater(publish, throwsA(isA<GateError>()));

      expect(gh.events, isEmpty);
      expect(await f.git(<String>['rev-parse', 'HEAD']), before);
    });
  });

  test('publish-plan refuses a version that is not one step from the '
      'merge-base (A13, A16)', () async {
    await f.git(<String>['push', '-q', 'origin', 'HEAD:dev']);
    f
      ..write('docs/specs/topic/requirements.md', _kRequirements)
      ..write(
        'docs/specs/topic/plan.md',
        '${kPlan2.replaceFirst('format: 2', 'format: 3')}'
            '\n## Versions\n\n| Package | From | To | Step |\n'
            '| --- | --- | --- | --- |\n'
            '| demo | 0.1.0 | 0.3.0 | 01-01 |\n',
      )
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: 'version: 0.3.0\n'),
      )
      ..write(
        'packages/demo/pubspec.yaml',
        f.ws
            .read('packages/demo/pubspec.yaml')
            .replaceFirst('version: 0.1.0', 'version: 0.2.0'),
      );
    await f.git(<String>['add', '-A']);
    await f.git(<String>['commit', '-q', '-m', 'deps']);

    final GateResult result = await publish();

    expect(result.ok, isFalse);
    expect(result.summary, startsWith('plan-check failed'));
    expect(
      result.data['issues'],
      contains(contains('not one step from 0.1.0')),
    );
    expect(gh.events, isEmpty);
  });

  test(
    'publish-plan with nothing new in the plan dir makes no commit',
    () async {
      _writePlan(f, <(int, String)>[(4, 'agent')]);
      final List<String> first = <String>[];
      await publish(say: first.add);
      expect(first, contains('✔ committed docs/specs/topic'));
      final String head = await f.git(<String>['rev-parse', 'HEAD']);

      final List<String> second = <String>[];
      await publish(say: second.add);

      expect(await f.git(<String>['rev-parse', 'HEAD']), head);
      expect(second.where((String l) => l.startsWith('✔ committed')), isEmpty);
    },
  );

  test('planned_steps counts only agent steps', () async {
    _writePlan(f, <(int, String)>[(4, 'agent'), (3, 'human')]);

    await publish();

    final String doc = await published('docs/specs/topic/requirements.md');
    expect(doc, contains('planned_steps: 4\n'));
    expect(doc, contains('planned_days: 1\n---'));
  });

  test('publish-plan refuses to run off the feature branch', () async {
    _writePlan(f, <(int, String)>[(4, 'agent')]);
    await f.git(<String>['switch', '-q', '-c', 'other']);

    await expectLater(
      publish,
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'publish-plan runs on feat-topic in the feature worktree',
        ),
      ),
    );
    expect(gh.events, isEmpty);
  });

  test(
    'publish-plan refuses a requirements doc without a GitHub issue cell',
    () async {
      _writePlan(f, <(int, String)>[(4, 'agent')]);
      f.write(
        'docs/specs/topic/requirements.md',
        _kRequirements.replaceFirst(
          '| **GitHub issue** | [#5](https://github.com/o/r/issues/5) |\n',
          '',
        ),
      );

      await expectLater(
        publish,
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'docs/specs/topic/requirements.md has no GitHub issue — fill the '
                '**GitHub issue** cell',
          ),
        ),
      );
      expect(gh.events, isEmpty);
    },
  );

  test('without a config it writes planned_steps but no planned_days and sets '
      'no Estimate', () async {
    _writePlan(f, <(int, String)>[(4, 'agent')]);

    final GateResult r = await publishPlan(
      f.ws,
      'topic',
      gh,
      (_) {},
      board: board,
      repoFor: repoFor,
      configFiles: IoConfigFiles(f.ws.files),
      clock: const SystemClock(),
    );

    expect(r.ok, isTrue, reason: '${r.data}');
    final String doc = await published('docs/specs/topic/requirements.md');
    expect(doc, contains('planned_steps: 4\n'));
    expect(doc, isNot(contains('planned_days')));
    expect(board.fields[5], isNull);
  });

  test(
    'without a board it still opens the feature PR and links the issue',
    () async {
      _writePlan(f, <(int, String)>[(4, 'agent')]);

      final GateResult r = await publishPlan(
        f.ws,
        'topic',
        gh,
        (_) {},
        repoFor: repoFor,
        configFiles: IoConfigFiles(f.ws.files),
        clock: const SystemClock(),
        config: _kConfig,
      );

      expect(r.ok, isTrue, reason: '${r.data}');
      expect(events('createPr'), <String>['createPr feat-topic']);
      expect(gh.prs['feat-topic']!.linkedIssues, <int>[5]);
      expect(board.statuses, isEmpty);
    },
  );
}
