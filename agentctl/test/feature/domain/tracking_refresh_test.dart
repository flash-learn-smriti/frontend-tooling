import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart' show chainFixture;
import '../../support/fake_board.dart';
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

void main() {
  late Fixture f;
  late Directory origin;
  late FakeGitHub gh;
  late FakeBoard board;
  late List<String> said;

  setUp(() async {
    (f, origin) = await chainFixture();
    const String path = 'docs/specs/topic/requirements.md';
    f.write(
      path,
      f.ws
          .read(path)
          .replaceFirst('| **PR** |', '| **GitHub issue** | #7 |\n| **PR** |'),
    );
    f.write(
      'docs/specs/topic/chains/02-second/02-01-c.md',
      stepFile(id: '02-01'),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'plan']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
    await f.git(<String>['switch', '-q', '-c', 'feat-topic--01']);
    f.write('one.txt', 'one\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'feat: step one\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: done',
    ]);
    await f.git(<String>['push', '-q', '-u', 'origin', 'feat-topic--01']);
    await f.git(<String>['switch', '-q', 'feat-topic']);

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
      ..startDates[7] = DateTime.utc(2026, 10);
    said = <String>[];
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
  });

  group('refreshFeaturePrChains', () {
    test('lists each chain with its PR state and ticks a merged one', () async {
      gh.prs['feat-topic'] = const PullRequest(
        20,
        'https://pr/20',
        'OPEN',
        isDraft: true,
        base: 'dev',
      );
      gh.prs['feat-topic--01'] = const PullRequest(
        1,
        'https://pr/1',
        'MERGED',
        base: 'feat-topic',
      );
      gh.prs['feat-topic--02'] = const PullRequest(
        2,
        'https://pr/2',
        'OPEN',
        isDraft: true,
        base: 'feat-topic--01',
      );

      await refreshFeaturePrChains(f.ws, Plan.load(f.ws, 'topic'), gh, 7);

      expect(
        gh.prs['feat-topic']!.body,
        allOf(
          contains('- [x] 01 First — https://pr/1 (merged)'),
          contains('- [ ] 02 Second — https://pr/2 (running)'),
        ),
      );
    });

    test('a missing feature PR is left alone', () async {
      gh.prs.remove('feat-topic');
      await refreshFeaturePrChains(f.ws, Plan.load(f.ws, 'topic'), gh, 7);

      expect(gh.calls, <String>['findPr']);
      expect(gh.events, isEmpty);
    });

    test('an unchanged body is not edited again', () async {
      gh.prs['feat-topic'] = const PullRequest(
        20,
        'https://pr/20',
        'OPEN',
        isDraft: true,
        base: 'dev',
      );
      final Plan plan = Plan.load(f.ws, 'topic');
      await refreshFeaturePrChains(f.ws, plan, gh, 7);
      expect(gh.calls.where((String c) => c == 'editPr'), hasLength(1));

      await refreshFeaturePrChains(f.ws, plan, gh, 7);

      expect(gh.calls.where((String c) => c == 'editPr'), hasLength(1));
    });
  });

  group('ghSync', () {
    Future<GateResult> sync({bool onBoard = true}) => ghSync(
      f.ws,
      'topic',
      gh,
      said.add,
      board: onBoard ? board : null,
      config: _kConfig,
      repoFor: repoFor,
      clock: const SystemClock(),
    );

    test('a feature without a GitHub issue cell is refused by name', () async {
      const String path = 'docs/specs/topic/requirements.md';
      f.write(
        path,
        f.ws.read(path).replaceFirst('| **GitHub issue** | #7 |\n', ''),
      );

      await expectLater(
        sync(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'docs/specs/topic/requirements.md has no GitHub issue — fill the '
                '**GitHub issue** cell',
          ),
        ),
      );
    });

    test('its summary and reports name every change, in order', () async {
      final GateResult r = await sync();

      const List<String> lines = <String>[
        'chain 01: https://pr/1 linked to #11',
        'chain 01: #11 → inReview',
        'chain 01: #11 checklist 2 done',
        'chain 02: #12 blocked by #11',
        'chain 02: #12 → ready',
        'https://pr/20 linked to #7',
      ];
      expect(r.summary, lines.join('\n'));
      expect(said, lines);
    });

    test('without a board it reports no card moves', () async {
      final GateResult r = await sync(onBoard: false);

      expect(
        r.summary,
        <String>[
          'chain 01: https://pr/1 linked to #11',
          'chain 01: #11 checklist 2 done',
          'chain 02: #12 blocked by #11',
          'https://pr/20 linked to #7',
        ].join('\n'),
      );
      expect(board.events, isEmpty);
    });
  });
}
