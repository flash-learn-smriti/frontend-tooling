import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/publish_milestone.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/domain/milestone.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_board.dart';
import '../../support/fake_github.dart';
import '../../support/function_clock.dart';

const String _kNotePath = 'docs/milestones/app_settings.md';

const AgentctlConfig _kConfig = AgentctlConfig(
  board: BoardConfig(
    owner: 'o',
    number: 1,
    fields: <String, String>{},
    statuses: <BoardStatus, String>{},
  ),
  stepsPerDay: 10,
);

String _feature(
  String topic, {
  String priority = 'P1',
  String steps = '[15, 25]',
  String dependsOn = '[]',
  String? issue,
}) =>
    '  - topic: $topic\n'
    '    title: Title of $topic\n'
    '${issue == null ? '' : '    issue: $issue\n'}'
    '    priority: $priority\n'
    '    steps: $steps\n'
    '    depends_on: $dependsOn\n'
    '    brief: |\n'
    '      Brief of $topic.\n';

String _note(String features) =>
    '---\ntags: [milestone]\nslug: app_settings\ntitle: App settings\n'
    'start: 2026-10-01\nfeatures:\n$features---\n'
    '# App settings\n\n## Goal\n\nA settings page for students.\nSecond line.\n\n'
    '## Features\n';

final String _kThreeFeatures =
    _feature('a', issue: '163', steps: '[10, 30]') +
    _feature('b', steps: '[5, 20]', dependsOn: '[a]') +
    _feature('c', priority: 'P2', steps: '[2, 4]');

DateTime _d(int month, int day) => DateTime.utc(2026, month, day);

void main() {
  late Fixture f;
  late Directory origin;
  late FakeGitHub gh;
  late FakeBoard board;

  setUp(() async {
    f = await Fixture.create();
    origin = Directory.systemTemp.createTempSync('agentctl_dev_origin_');
    await f.git(<String>['init', '-q', '--bare', origin.path]);
    // ponytail: receive-pack's detached `git maintenance --auto` would race the
    // teardown's delete, so `receive.autogc` is turned off.
    await f.git(<String>[
      '-C',
      origin.path,
      'config',
      'receive.autogc',
      'false',
    ]);
    await f.git(<String>['remote', 'add', 'origin', origin.path]);
    f.write(
      'tool/agentctl/templates/commit.md',
      File('templates/commit.md').readAsStringSync(),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'tooling']);
    await f.git(<String>['switch', '-q', '-c', 'dev']);
    await f.git(<String>['push', '-q', '-u', 'origin', 'dev']);
    gh = FakeGitHub();
    board = FakeBoard();
    gh.issues[163] = const Issue(
      163,
      'https://issue/163',
      'OPEN',
      title: 'An old title',
    );
    board.statuses[163] = BoardStatus.ready;
  });

  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
  });

  Future<GateResult> publish({bool noBoard = false}) => publishMilestone(
    f.ws,
    'app_settings',
    gh: gh,
    board: noBoard ? null : board,
    config: _kConfig,
    repo: Repo(
      f.ws,
      environment: const <String, String>{},
      git: GitRepository(
        f.ws,
        InfraRetry(clock: FunctionClock(DateTime.now, (_) async {})),
      ),
    ),
  );

  int issueNo(String title) =>
      gh.issues.values.firstWhere((Issue i) => i.title == title).number;

  Future<String> head() => f.git(<String>['rev-parse', 'HEAD']);

  test('creates the milestone and two issues, reuses #163, and puts all three in milestone and board (A18)', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();

    expect(gh.milestones.values.map((Milestone m) => m.title), <String>[
      'App settings',
    ]);
    final List<String> created = gh.events
        .where((String e) => e.startsWith('issue '))
        .toList();
    expect(created, <String>['issue Title of b', 'issue Title of c']);
    expect(gh.issues[issueNo('Title of b')]!.body, contains('Brief of b.'));
    expect(gh.issues[issueNo('Title of c')]!.body, contains('Brief of c.'));
    for (final int n in <int>[
      163,
      issueNo('Title of b'),
      issueNo('Title of c'),
    ]) {
      expect(gh.issues[n]!.milestone, 'App settings', reason: '#$n');
      expect(board.fields.containsKey(n), isTrue, reason: '#$n');
    }
  });

  test('new board items are Backlog and #163 keeps its status (A18)', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();

    expect(board.statuses[issueNo('Title of b')], BoardStatus.backlog);
    expect(board.statuses[issueNo('Title of c')], BoardStatus.backlog);
    expect(board.statuses[163], BoardStatus.ready);
    expect(
      board.events.where((String e) => e.startsWith('setStatus 163')),
      isEmpty,
    );
  });

  test('a second run with no changes makes no create calls (A19)', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();
    gh.events.clear();
    board.events.clear();
    final String before = await head();

    await publish();

    bool create(String e) =>
        e.startsWith('createMilestone') ||
        e.startsWith('issue ') ||
        e.startsWith('setStatus');
    expect(gh.events.where(create), isEmpty);
    expect(board.events.where(create), isEmpty);
    expect(await head(), before);
  });

  test(
    'reports a milestone issue missing from the note and closes nothing (A20)',
    () async {
      f.write(_kNotePath, _note(_kThreeFeatures));
      await publish();
      gh.issues[300] = const Issue(
        300,
        'u',
        'OPEN',
        title: 'Dropped feature',
        milestone: 'App settings',
        milestoneNumber: 1,
      );

      final GateResult result = await publish();

      expect(
        result.summary,
        contains('#300 is in the milestone but not in the note'),
      );
      expect(gh.events.where((String e) => e.startsWith('close')), isEmpty);
      expect(gh.issues[300]!.state, 'OPEN');
    },
  );

  test("marks B's issue blocked by A's (A21)", () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();

    expect(gh.blockedByLinks[issueNo('Title of b')], <int>{163});
    expect(gh.blockedByLinks[issueNo('Title of c')], isNull);
  });

  test('a blocker already recorded is not added again', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();
    gh.events.clear();

    await publish();

    expect(
      gh.events.where((String e) => e.startsWith('addBlockedBy')),
      isEmpty,
    );
  });

  test('a #<n> dependency blocks by that issue', () async {
    f.write(_kNotePath, _note(_feature('a', dependsOn: "['#12']")));
    await publish();

    expect(gh.blockedByLinks[issueNo('Title of a')], <int>{12});
  });

  test('fails on a cycle before any commit or GitHub call (A22)', () async {
    f.write(
      _kNotePath,
      _note(_feature('a', dependsOn: '[b]') + _feature('b', dependsOn: '[a]')),
    );
    final String before = await head();

    await expectLater(
      publish(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          contains('dependency cycle'),
        ),
      ),
    );

    expect(gh.events, isEmpty);
    expect(board.events, isEmpty);
    expect(await head(), before);
  });

  test(
    'fails on a board missing Draft before the first GitHub write (A23)',
    () async {
      f.write(_kNotePath, _note(_kThreeFeatures));
      board.options.remove(BoardStatus.draft);
      final String before = await head();

      await expectLater(publish(), throwsA(isA<GateError>()));

      expect(gh.events, isEmpty);
      expect(board.events, <String>['ensureReady']);
      expect(await head(), before);
    },
  );

  test('sets Priority, Size, Estimate, Start and Target date, and the milestone due date (A42, A43)', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();

    expect(board.fields[163], <String, Object>{
      'priority': 'P1',
      'size': 'L',
      'estimate': 3,
      'start': _d(10, 1),
      'target': _d(10, 3),
    });
    expect(board.fields[issueNo('Title of b')], <String, Object>{
      'priority': 'P1',
      'size': 'M',
      'estimate': 2,
      'start': _d(10, 4),
      'target': _d(10, 5),
    });
    expect(board.fields[issueNo('Title of c')]!['start'], _d(10, 6));
    expect(gh.milestones[1]!.dueOn, _d(10, 6));
    expect(
      gh.milestones[1]!.description,
      'A settings page for students. Second line.\n\n$_kNotePath',
    );
  });

  test('updates a milestone whose due date changed and leaves a matching one alone', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();
    gh.events.clear();
    await publish();
    expect(
      gh.events.where((String e) => e.startsWith('updateMilestone')),
      isEmpty,
    );

    f.write(
      _kNotePath,
      _note(_kThreeFeatures.replaceAll('[2, 4]', '[30, 40]')),
    );
    await publish();

    expect(
      gh.events.where((String e) => e.startsWith('updateMilestone')),
      hasLength(1),
    );
    expect(gh.milestones[1]!.dueOn, _d(10, 9));
  });

  test('refuses off dev or with other uncommitted changes before any commit or GitHub call (A50)', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    final String before = await head();

    f.write('stray.txt', 'x');
    await expectLater(publish(), throwsA(isA<GateError>()));
    f.delete('stray.txt');

    await f.git(<String>['switch', '-q', '-c', 'feat-x']);
    await expectLater(publish(), throwsA(isA<GateError>()));

    expect(gh.events, isEmpty);
    expect(board.events, isEmpty);
    expect(await head(), before);
  });

  test('commits the note to dev and pushes it', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();

    expect(await f.lastSubject(), 'docs(milestone): app_settings');
    expect(
      await f.git(<String>['log', '-1', '--format=%B']),
      allOf(contains('Agent-Topic:'), isNot(contains('Agent-Chain'))),
    );
    expect(
      await f.git(<String>['diff', '--name-only', 'HEAD~1', 'HEAD']),
      _kNotePath,
    );
    expect(await f.git(<String>['rev-parse', 'origin/dev']), await head());
  });

  test('works without a board', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish(noBoard: true);

    expect(gh.milestones, hasLength(1));
    expect(board.events, isEmpty);
  });

  test('a push rejected because origin dev moved says to pull first and keeps '
      'the local commit', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await f.git(<String>['switch', '-q', '-c', 'side']);
    f.write('side.txt', 'side\n');
    await f.git(<String>['add', 'side.txt']);
    await f.git(<String>['commit', '-q', '-m', 'side']);
    await f.git(<String>['push', '-q', 'origin', 'side:dev']);
    await f.git(<String>['switch', '-q', 'dev']);

    await expectLater(
      publish,
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(
            contains('rejected'),
            endsWith('\nPull first: git pull --rebase, then re-run'),
          ),
        ),
      ),
    );

    expect(await f.lastSubject(), 'docs(milestone): app_settings');
    expect(gh.events, isEmpty);
  });

  test('a push that fails for another reason is passed on without the pull '
      'hint', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await f.git(<String>[
      'remote',
      'set-url',
      'origin',
      '${origin.path}-missing',
    ]);

    await expectLater(
      publish,
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(
            contains('does not appear to be a git repository'),
            isNot(contains('Pull first')),
          ),
        ),
      ),
    );

    expect(await f.lastSubject(), 'docs(milestone): app_settings');
    expect(gh.events, isEmpty);
  });

  test('refuses to run off dev before reading the note', () async {
    await f.git(<String>['switch', '-q', '-c', 'feat-x']);

    await expectLater(
      publish,
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'publish-milestone runs on dev in the main checkout; '
              'switch with: git switch dev',
        ),
      ),
    );
    expect(gh.events, isEmpty);
  });

  test(
    'refuses a missing milestone note and names the command that writes it',
    () async {
      await expectLater(
        publish,
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            '$_kNotePath not found — write it with /agentctl:plan-milestone',
          ),
        ),
      );
      expect(gh.events, isEmpty);
    },
  );

  test(
    'the first run reports the commit, the milestone and each issue verb',
    () async {
      f.write(_kNotePath, _note(_kThreeFeatures));

      final GateResult r = await publish();

      final List<String> lines = r.summary.split('\n');
      expect(lines.first, '✔ committed and pushed $_kNotePath');
      expect(
        lines,
        contains(startsWith('✔ created milestone "App settings" due ')),
      );
      expect(r.data['milestone'], 'App settings');
      expect(r.data['issues'], <String, String>{
        '#163': 'updated',
        '#${issueNo('Title of b')}': 'created',
        '#${issueNo('Title of c')}': 'created',
      });
      expect(r.data.containsKey('not_in_note'), isFalse);
    },
  );

  test('a second run reports the milestone as up to date and every issue as '
      'reused', () async {
    f.write(_kNotePath, _note(_kThreeFeatures));
    await publish();

    final GateResult r = await publish();

    expect(
      r.summary.split('\n').first,
      '• milestone "App settings" is up to date',
    );
    expect(r.data['issues'], <String, String>{
      '#163': 'reused',
      '#${issueNo('Title of b')}': 'reused',
      '#${issueNo('Title of c')}': 'reused',
    });
  });

  test('featureIssueBody is the brief and the estimate line', () {
    final MilestoneNote note = MilestoneNote.parse(
      _kNotePath,
      _note(_feature('a')),
    );
    final String body = featureIssueBody(
      schedule(note, stepsPerDay: 10).single,
    );

    expect(body, startsWith('Brief of a.'));
    expect(body, contains('<!-- agentctl:estimate steps=25 days=3 -->'));
  });
}
