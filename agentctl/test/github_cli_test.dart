import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/data/datasources/gh_command.dart';
import 'package:agentctl/src/github/data/repositories/github_repository.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

import 'support/function_clock.dart';
import 'support/recording_shell.dart';
import 'support/throwing_github.dart';

String _pr(
  int number,
  String state, {
  String base = 'feat-t',
  String oid = '',
}) => jsonEncode(<String, Object>{
  'number': number,
  'url': 'https://pr/$number',
  'state': state,
  'isDraft': false,
  'baseRefName': base,
  'headRefOid': oid,
});

void main() {
  late RecordingShell shell;
  late ThrowingGitHub gh;
  setUp(() {
    shell = RecordingShell();
    gh = ThrowingGitHub(
      GitHubRepository(
        Workspace('/w', shell, files: const IoFileStore()),
        InfraRetry(clock: const SystemClock()),
      ),
    );
  });

  group('findPr', () {
    test('asks gh for baseRefName and headRefOid and maps them', () async {
      shell.on(
        (String e, List<String> a) => a.contains('list'),
        ProcResult(
          0,
          '[${_pr(7, 'OPEN', base: 'feat-t--01', oid: 'abc')}]',
          '',
        ),
      );
      final PullRequest? pr = await gh.findPr(
        head: 'feat-t--02',
        base: 'feat-t--01',
      );
      final List<dynamic> args = shell.calls.single.$2;
      expect(args, containsAllInOrder(<dynamic>['--head', 'feat-t--02']));
      expect(args, containsAllInOrder(<dynamic>['--base', 'feat-t--01']));
      expect(
        args[args.indexOf('--json') + 1],
        allOf(contains('baseRefName'), contains('headRefOid')),
      );
      expect(pr!.base, 'feat-t--01');
      expect(pr.headOid, 'abc');
    });

    test("without a base lists the head's PRs across every base", () async {
      shell.on(
        (String e, List<String> a) => a.contains('list'),
        ProcResult(
          0,
          '[${_pr(3, 'CLOSED', base: 'dev')}, ${_pr(4, 'OPEN')}]',
          '',
        ),
      );
      final PullRequest? pr = await gh.findPr(head: 'feat-t--01');
      expect(shell.calls.single.$2, isNot(contains('--base')));
      expect(pr!.number, 4);
    });
  });

  group('findPrs', () {
    String named(String head, int number, String state) =>
        jsonEncode(<String, Object?>{
          ...jsonDecode(_pr(number, state)) as Map<String, Object?>,
          'headRefName': head,
        });

    test('asks gh search for every PR whose head starts with the prefix', () async {
      shell.on(
        (String e, List<String> a) => a.contains('list'),
        ProcResult(
          0,
          '[${named('feat-t', 1, 'OPEN')}, ${named('feat-t--01', 2, 'MERGED')}, '
              '${named('feat-t--02', 3, 'OPEN')}]',
          '',
        ),
      );

      final Map<String, PullRequest> prs = await gh.findPrs(
        headPrefix: 'feat-t',
      );

      final List<dynamic> args = shell.calls
          .firstWhere(((String, List<dynamic>) c) => c.$2.contains('--search'))
          .$2;
      expect(
        args.take(6),
        orderedEquals(<dynamic>[
          'pr',
          'list',
          '--search',
          'head:feat-t',
          '--state',
          'all',
        ]),
      );
      expect(args, containsAllInOrder(<dynamic>['--search', 'head:feat-t']));
      expect(args[args.indexOf('--json') + 1], contains('headRefName'));
      expect(args, contains('--limit'));
      expect(prs.keys, <String>['feat-t', 'feat-t--01', 'feat-t--02']);
      expect(prs['feat-t--01']!.merged, isTrue);
      expect(prs['feat-t--02']!.number, 3);
    });

    test('drops a branch that only shares the search text, and prefers an '
        'open or merged PR to a closed one', () async {
      shell.on(
        (String e, List<String> a) => a.contains('list'),
        ProcResult(
          0,
          '[${named('feat-t--01', 5, 'CLOSED')}, ${named('feat-t--01', 6, 'OPEN')}, '
              '${named('other-feat-t', 7, 'OPEN')}]',
          '',
        ),
      );

      final Map<String, PullRequest> prs = await gh.findPrs(
        headPrefix: 'feat-t',
      );

      expect(prs.keys, <String>['feat-t--01']);
      expect(prs['feat-t--01']!.number, 6);
    });

    test('finds an open PR the search index has not picked up yet', () async {
      shell
        ..on(
          (String e, List<String> a) => a.contains('--search'),
          ProcResult(0, '[${named('feat-t--01', 2, 'OPEN')}]', ''),
        )
        ..on(
          (String e, List<String> a) => a.contains('list'),
          ProcResult(
            0,
            '[${named('feat-t--01', 2, 'OPEN')}, ${named('feat-t--02', 3, 'OPEN')}, '
                '${named('other', 4, 'OPEN')}]',
            '',
          ),
        );

      final Map<String, PullRequest> prs = await gh.findPrs(
        headPrefix: 'feat-t',
      );

      final (String, List<dynamic>) listing = shell.calls.firstWhere(
        ((String, List<dynamic>) c) => !c.$2.contains('--search'),
      );
      expect(listing.$2, containsAllInOrder(<dynamic>['--state', 'open']));
      expect(prs.keys, <String>['feat-t--01', 'feat-t--02']);
      expect(prs['feat-t--02']!.number, 3);
    });

    test('without any PR is an empty map', () async {
      shell.on(
        (String e, List<String> a) => a.contains('list'),
        const ProcResult(0, '[]', ''),
      );
      expect(await gh.findPrs(headPrefix: 'feat-t'), isEmpty);
    });
  });

  test('findPr maps the body and the linked issues', () async {
    shell.on(
      (String e, List<String> a) => a.contains('list'),
      ProcResult(
        0,
        jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            ...jsonDecode(_pr(7, 'OPEN')) as Map<String, Object?>,
            'body': 'Closes #8',
            'closingIssuesReferences': <Map<String, int>>[
              <String, int>{'number': 8},
            ],
          },
        ]),
        '',
      ),
    );
    final PullRequest? pr = await gh.findPr(head: 'feat-t--01');
    final List<dynamic> args = shell.calls.single.$2;
    expect(
      args[args.indexOf('--json') + 1],
      allOf(contains('body'), contains('closingIssuesReferences')),
    );
    expect(pr!.body, 'Closes #8');
    expect(pr.linkedIssues, <int>[8]);
  });

  test('defaultBranch asks gh once', () async {
    shell.on(
      (String e, List<String> a) => a.contains('view'),
      const ProcResult(0, 'main\n', ''),
    );
    expect(await gh.defaultBranch(), 'main');
    expect(await gh.defaultBranch(), 'main');
    expect(shell.calls, hasLength(1));
  });

  test('editIssue passes the body as a file', () async {
    await gh.editIssue(8, body: 'x');
    expect(
      shell.calls.single.$2,
      containsAllInOrder(<dynamic>['issue', 'edit', '8', '--body-file']),
    );
  });

  test('closeMilestone patches its state to closed', () async {
    await gh.closeMilestone(3);
    expect(
      shell.calls.single.$2,
      containsAllInOrder(<dynamic>[
        'PATCH',
        'repos/{owner}/{repo}/milestones/3',
        '-f',
        'state=closed',
      ]),
    );
  });

  test('editPr with a base passes --base', () async {
    await gh.editPr(7, base: 'feat-t');
    expect(
      shell.calls.single.$2,
      containsAllInOrder(<dynamic>['pr', 'edit', '7', '--base', 'feat-t']),
    );
  });

  group('milestones and dependencies', () {
    bool hasPath(List<String> a, String suffix) =>
        a.any((String x) => x.startsWith('repos/{owner}/{repo}/$suffix'));

    test('issue reads title, body and milestone', () async {
      shell.on(
        (String e, List<String> a) => a.contains('view'),
        ProcResult(
          0,
          jsonEncode(<String, Object>{
            'number': 12,
            'url': 'https://issue/12',
            'state': 'OPEN',
            'title': 'T',
            'body': 'B',
            'milestone': <String, Object>{'number': 3, 'title': 'M1'},
          }),
          '',
        ),
      );
      final Issue issue = await gh.issue(12);
      final List<dynamic> args = shell.calls.single.$2;
      expect(
        args,
        containsAllInOrder(<dynamic>['issue', 'view', '12', '--json']),
      );
      expect(
        args[args.indexOf('--json') + 1],
        'number,url,state,title,body,milestone',
      );
      expect(issue.title, 'T');
      expect(issue.body, 'B');
      expect(issue.milestone, 'M1');
      expect(issue.milestoneNumber, 3);
    });

    test('issue without a milestone maps to null', () async {
      shell.on(
        (String e, List<String> a) => a.contains('view'),
        ProcResult(
          0,
          jsonEncode(<String, Object?>{
            'number': 12,
            'url': 'u',
            'state': 'OPEN',
            'title': 'T',
            'body': '',
            'milestone': null,
          }),
          '',
        ),
      );
      final Issue issue = await gh.issue(12);
      expect(issue.milestone, isNull);
      expect(issue.milestoneNumber, isNull);
    });

    test(
      'findMilestone matches the exact title across open and closed milestones',
      () async {
        shell.on(
          (String e, List<String> a) => hasPath(a, 'milestones?'),
          ProcResult(
            0,
            jsonEncode(<Map<String, Object?>>[
              <String, Object?>{
                'number': 1,
                'title': 'M10',
                'description': '',
                'due_on': null,
              },
              <String, Object>{
                'number': 2,
                'title': 'M1',
                'description': 'd',
                'due_on': '2026-10-05T00:00:00Z',
              },
            ]),
            '',
          ),
        );
        final Milestone? m = await gh.findMilestone('M1');
        expect(shell.calls.single.$2, <String>[
          'api',
          'repos/{owner}/{repo}/milestones?state=all&per_page=100',
        ]);
        expect(m!.number, 2);
        expect(m.description, 'd');
        expect(m.dueOn, DateTime.utc(2026, 10, 5));
        expect(await gh.findMilestone('nope'), isNull);
      },
    );

    test('createMilestone posts title, description and due_on', () async {
      shell.on(
        (String e, List<String> a) => a.contains('POST'),
        ProcResult(
          0,
          jsonEncode(<String, Object>{
            'number': 4,
            'title': 'M',
            'description': 'D',
            'due_on': '2026-10-05T00:00:00Z',
          }),
          '',
        ),
      );
      final Milestone m = await gh.createMilestone(
        'M',
        description: 'D',
        dueOn: DateTime.utc(2026, 10, 5),
      );
      expect(
        shell.calls.single.$2,
        containsAllInOrder(<dynamic>[
          'api',
          '-X',
          'POST',
          'repos/{owner}/{repo}/milestones',
          '-f',
          'title=M',
          '-f',
          'description=D',
          '-f',
          'due_on=2026-10-05T00:00:00Z',
        ]),
      );
      expect(m.number, 4);
    });

    test('createMilestone without a due date sends no due_on', () async {
      shell.on(
        (String e, List<String> a) => a.contains('POST'),
        ProcResult(
          0,
          jsonEncode(<String, Object>{'number': 4, 'title': 'M'}),
          '',
        ),
      );
      await gh.createMilestone('M');
      expect(shell.calls.single.$2.join(' '), isNot(contains('due_on')));
    });

    test('updateMilestone patches only what is given', () async {
      await gh.updateMilestone(4, dueOn: DateTime.utc(2026, 10, 9));
      expect(shell.calls.single.$2, <String>[
        'api',
        '-X',
        'PATCH',
        'repos/{owner}/{repo}/milestones/4',
        '-f',
        'due_on=2026-10-09T00:00:00Z',
      ]);
    });

    test('milestoneIssues lists every state for the milestone title', () async {
      shell.on(
        (String e, List<String> a) => a.contains('list'),
        ProcResult(
          0,
          jsonEncode(<Map<String, Object>>[
            <String, Object>{
              'number': 5,
              'url': 'u',
              'state': 'CLOSED',
              'title': 'F',
              'body': 'b',
              'milestone': <String, Object>{'number': 4, 'title': 'M'},
            },
          ]),
          '',
        ),
      );
      final List<Issue> issues = await gh.milestoneIssues('M');
      expect(
        shell.calls.single.$2,
        containsAllInOrder(<dynamic>[
          'issue',
          'list',
          '--milestone',
          'M',
          '--state',
          'all',
        ]),
      );
      expect(shell.calls.single.$2, contains('--limit'));
      expect(issues.single.number, 5);
      expect(issues.single.milestone, 'M');
    });

    test(
      'setMilestone patches the issue or PR with the milestone number',
      () async {
        await gh.setMilestone(9, 4);
        expect(shell.calls.single.$2, <String>[
          'api',
          '-X',
          'PATCH',
          'repos/{owner}/{repo}/issues/9',
          '-F',
          'milestone=4',
        ]);
      },
    );

    test("addBlockedBy posts the blocker's numeric id to dependencies/blocked_by (A21)", () async {
      shell
        ..on(
          (String e, List<String> a) =>
              hasPath(a, 'issues/8/dependencies/blocked_by') &&
              !a.contains('POST'),
          const ProcResult(0, '[]', ''),
        )
        ..on(
          (String e, List<String> a) => a.contains('--jq'),
          const ProcResult(0, '777\n', ''),
        );
      await gh.addBlockedBy(8, 3);
      final List<dynamic> post = shell.calls.last.$2;
      expect(post, <String>[
        'api',
        '-X',
        'POST',
        'repos/{owner}/{repo}/issues/8/dependencies/blocked_by',
        '-F',
        'issue_id=777',
      ]);
    });

    test('addBlockedBy ignores a link that already exists (A41)', () async {
      shell.on(
        (String e, List<String> a) =>
            hasPath(a, 'issues/8/dependencies/blocked_by'),
        ProcResult(
          0,
          jsonEncode(<Map<String, Object>>[
            <String, Object>{
              'number': 3,
              'html_url': 'u',
              'state': 'open',
              'title': '',
              'body': '',
            },
          ]),
          '',
        ),
      );
      await gh.addBlockedBy(8, 3);
      expect(
        shell.calls.where(((String, List<dynamic>) c) => c.$2.contains('POST')),
        isEmpty,
        reason: 'the existing link is read first, never re-posted',
      );
    });

    test('addSubIssue ignores a child already under the parent', () async {
      shell.on(
        (String e, List<String> a) => hasPath(a, 'issues/1/sub_issues'),
        ProcResult(
          0,
          jsonEncode(<Map<String, Object>>[
            <String, Object>{
              'number': 5,
              'html_url': 'u',
              'state': 'open',
              'title': '',
              'body': '',
            },
          ]),
          '',
        ),
      );
      await gh.addSubIssue(1, 5);
      expect(
        shell.calls.where(((String, List<dynamic>) c) => c.$2.contains('POST')),
        isEmpty,
        reason: 'the existing child is read first, never re-posted',
      );
    });

    test("addSubIssue posts the child's numeric id to sub_issues", () async {
      shell
        ..on(
          (String e, List<String> a) =>
              hasPath(a, 'issues/1/sub_issues') && !a.contains('POST'),
          const ProcResult(0, '[]', ''),
        )
        ..on(
          (String e, List<String> a) => a.contains('--jq'),
          const ProcResult(0, '555\n', ''),
        );
      await gh.addSubIssue(1, 5);
      expect(shell.calls.last.$2, <String>[
        'api',
        'repos/{owner}/{repo}/issues/1/sub_issues',
        '--method',
        'POST',
        '-F',
        'sub_issue_id=555',
      ]);
    });

    test("blockedBy maps REST's lower-case open state so the blocker counts as open (A24)", () async {
      shell.on(
        (String e, List<String> a) =>
            hasPath(a, 'issues/8/dependencies/blocked_by'),
        ProcResult(
          0,
          jsonEncode(<Map<String, Object>>[
            <String, Object>{
              'number': 3,
              'html_url': 'https://issue/3',
              'state': 'open',
              'title': 'A',
              'body': 'x',
            },
            <String, Object>{
              'number': 4,
              'html_url': 'https://issue/4',
              'state': 'closed',
              'title': 'B',
              'body': '',
            },
          ]),
          '',
        ),
      );
      final List<Issue> blockers = await gh.blockedBy(8);
      expect(blockers.map((Issue b) => b.number), <int>[3, 4]);
      expect(blockers[0].open, isTrue);
      expect(blockers[1].open, isFalse);
      expect(blockers[0].url, 'https://issue/3');
    });
  });

  group('infrastructure retries', () {
    late DateTime clock;
    late List<Duration> slept;
    late List<Map<String, Object?>> records;
    const ProcResult down = ProcResult(1, '', 'HTTP 502: Bad Gateway');

    setUp(() {
      clock = DateTime.utc(2026, 10, 4);
      slept = <Duration>[];
      records = <Map<String, Object?>>[];
      gh = ThrowingGitHub(
        GitHubRepository(
          Workspace('/w', shell, files: const IoFileStore()),
          InfraRetry(
            clock: FunctionClock(() => clock, (Duration d) async {
              slept.add(d);
              clock = clock.add(d);
            }),
            record: (LedgerRow row) => records.add(row.toJson()),
          ),
        ),
      );
    });

    bool sub(List<dynamic> a, String x) => a.contains(x);

    test('ghCommand retries a 502 and answers the second try', () async {
      shell.onEach((String e, List<String> a) => sub(a, 'view'), <ProcResult>[
        down,
        const ProcResult(0, 'main\n', ''),
      ]);
      final Either<Failure, String> r = await ghCommand(
        shell,
        '/w',
        <String>['repo', 'view', '--json', 'defaultBranchRef'],
        files: const IoFileStore(),
        retry: InfraRetry(
          clock: FunctionClock(() => clock, (Duration d) async {
            slept.add(d);
            clock = clock.add(d);
          }),
          record: (LedgerRow row) => records.add(row.toJson()),
        ),
      );
      expect(r, right<Failure, String>('main'));
      expect(shell.calls, hasLength(2));
      expect(slept, <Duration>[const Duration(seconds: 5)]);
      expect(records.single, containsPair('what', startsWith('gh repo view')));
    });

    test('a failure that needs a human is thrown at once', () async {
      shell.on(
        (String e, List<String> a) => sub(a, 'view'),
        const ProcResult(1, '', 'gh: not logged in'),
      );
      await expectLater(
        gh.defaultBranch(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e,
            'a plain GateError',
            isNot(isA<InfraFailure>()),
          ),
        ),
      );
      expect(shell.calls, hasLength(1));
      expect(slept, isEmpty);
    });

    test(
      'a network that stays down ends as InfraFailure after 30 minutes',
      () async {
        shell.on((String e, List<String> a) => sub(a, 'view'), down);
        await expectLater(gh.defaultBranch(), throwsA(isA<InfraFailure>()));
        expect(
          slept.fold(Duration.zero, (Duration a, Duration b) => a + b),
          const Duration(minutes: 30),
        );
      },
    );

    test(
      'a retried createPr whose first try went through returns that PR',
      () async {
        shell
          ..on((String e, List<String> a) => sub(a, 'create'), down)
          ..on(
            (String e, List<String> a) => sub(a, 'list'),
            ProcResult(0, '[${_pr(7, 'OPEN')}]', ''),
          );
        final PullRequest pr = await gh.createPr(
          head: 'feat-t--01',
          base: 'feat-t',
          title: 'T',
          body: 'B',
        );
        expect(pr.number, 7);
        expect(
          shell.calls.where(((String, List<dynamic>) c) => sub(c.$2, 'create')),
          hasLength(1),
          reason: 'found by head branch before a second create',
        );
      },
    );

    test('a retried createPr that did not go through creates again', () async {
      shell
        ..onEach((String e, List<String> a) => sub(a, 'create'), <ProcResult>[
          down,
          const ProcResult(0, 'https://pr/9', ''),
        ])
        ..onEach((String e, List<String> a) => sub(a, 'list'), <ProcResult>[
          const ProcResult(0, '[]', ''),
          ProcResult(0, '[${_pr(9, 'OPEN')}]', ''),
        ]);
      final PullRequest pr = await gh.createPr(
        head: 'feat-t--01',
        base: 'feat-t',
        title: 'T',
        body: 'B',
      );
      expect(pr.number, 9);
      expect(
        shell.calls.where(((String, List<dynamic>) c) => sub(c.$2, 'create')),
        hasLength(2),
      );
    });

    test(
      'a retried createIssue returns the issue the first try made',
      () async {
        shell
          ..on((String e, List<String> a) => sub(a, 'create'), down)
          ..on(
            (String e, List<String> a) => sub(a, 'list'),
            ProcResult(
              0,
              jsonEncode(<Map<String, Object>>[
                <String, Object>{
                  'number': 5,
                  'url': 'u5',
                  'state': 'OPEN',
                  'title': '[t] Spec defect in 01-01: x',
                },
              ]),
              '',
            ),
          );
        final Issue issue = await gh.createIssue(
          title: '[t] Spec defect in 01-01: x',
          body: 'b',
        );
        expect(issue.number, 5);
        expect(
          shell.calls.where(((String, List<dynamic>) c) => sub(c.$2, 'create')),
          hasLength(1),
        );
      },
    );

    String marker(String? body) =>
        RegExp('<!-- agentctl:[^>]+ -->').firstMatch(body!)![0]!;

    test('commentPr ends its body with a hidden marker', () async {
      await gh.commentPr(4, 'halted');
      expect(shell.inputs.single, startsWith('halted'));
      expect(
        shell.inputs.single,
        matches(RegExp(r'<!-- agentctl:[^>]+ -->\s*$')),
      );
    });

    test('a retried comment whose marker is already there posts nothing', () async {
      shell.onEach(
        (String e, List<String> a) => sub(a, 'comment'),
        <ProcResult>[down],
      );
      shell.onCall(
        (String e, List<String> a) =>
            sub(a, 'api') && a.any((String x) => x.endsWith('/comments')),
        (_) => ProcResult(
          0,
          '${jsonEncode('earlier')}\n${jsonEncode('halted\n\n${marker(shell.inputs.first)}')}\n',
          '',
        ),
      );
      await gh.commentPr(4, 'halted');
      expect(
        shell.calls.where(((String, List<dynamic>) c) => sub(c.$2, 'comment')),
        hasLength(1),
      );
      expect(
        shell.calls
            .firstWhere(((String, List<dynamic>) c) => sub(c.$2, 'api'))
            .$2,
        contains('repos/{owner}/{repo}/issues/4/comments'),
      );
    });

    test('a retried comment whose marker is missing posts again', () async {
      shell
        ..onEach((String e, List<String> a) => sub(a, 'comment'), <ProcResult>[
          down,
          const ProcResult(0, '', ''),
        ])
        ..on(
          (String e, List<String> a) => sub(a, 'api'),
          ProcResult(0, '${jsonEncode('someone else')}\n', ''),
        );
      await gh.commentIssue(4, 'checklist');
      expect(
        shell.calls.where(((String, List<dynamic>) c) => sub(c.$2, 'comment')),
        hasLength(2),
      );
      expect(
        shell.inputs.where((String? i) => i != null && i.contains('checklist')),
        hasLength(2),
      );
    });

    test('a marker from another comment never stops a new one', () async {
      await gh.commentPr(4, 'one');
      final String first = marker(shell.inputs.first);
      await gh.commentPr(4, 'one');
      expect(marker(shell.inputs.last), isNot(first));
    });

    test('a retried review whose marker is already posted adds none', () async {
      shell.onEach((String e, List<String> a) => sub(a, 'POST'), <ProcResult>[
        down,
      ]);
      shell.onCall(
        (String e, List<String> a) =>
            sub(a, 'api') &&
            a.any((String x) => x.endsWith('/reviews')) &&
            !sub(a, 'POST'),
        (_) => ProcResult(
          0,
          '${jsonEncode('${(jsonDecode(shell.inputs.first!) as Map<String, Object?>)['body']}')}\n',
          '',
        ),
      );
      await gh.review(6, 'summary', <ReviewComment>[
        const ReviewComment('a.dart', 3, 'S1 body'),
      ]);
      expect(
        shell.calls.where(((String, List<dynamic>) c) => sub(c.$2, 'POST')),
        hasLength(1),
      );
    });

    test(
      'a review GitHub rejects for a line outside the diff folds into its body',
      () async {
        shell.onEach((String e, List<String> a) => sub(a, 'POST'), <ProcResult>[
          const ProcResult(1, '', 'HTTP 422: Line could not be resolved'),
          const ProcResult(0, '', ''),
        ]);
        await gh.review(6, 'summary', <ReviewComment>[
          const ReviewComment('a.dart', 3, 'S1 body'),
        ]);
        final List<Map<String, Object?>> posts = <Map<String, Object?>>[
          for (int i = 0; i < shell.calls.length; i++)
            if (sub(shell.calls[i].$2, 'POST'))
              jsonDecode(shell.inputs[i]!) as Map<String, Object?>,
        ];
        expect(posts, hasLength(2));
        expect(posts.last['comments'], isEmpty);
        expect(
          posts.last['body'],
          allOf(contains('summary'), contains('a.dart:3'), contains('S1 body')),
        );
      },
    );

    test(
      'a review that stays unreachable is not folded: InfraFailure',
      () async {
        shell.on((String e, List<String> a) => sub(a, 'POST'), down);
        await expectLater(
          gh.review(6, 'summary', <ReviewComment>[
            const ReviewComment('a.dart', 3, 'S1 body'),
          ]),
          throwsA(isA<InfraFailure>()),
        );
        expect(
          shell.inputs.whereType<String>().where(
            (String i) => i.contains('"comments":[]'),
          ),
          isEmpty,
        );
      },
    );

    test(
      "reviewComments lists the bodies of the PR's inline comments",
      () async {
        shell.on(
          (String e, List<String> a) => sub(a, 'api'),
          ProcResult(
            0,
            '${jsonEncode('S1 · x\n\nbody')}\n${jsonEncode('Q2')}\n',
            '',
          ),
        );
        expect(await gh.reviewComments(6), <String>['S1 · x\n\nbody', 'Q2']);
        expect(
          shell.calls.single.$2,
          contains('repos/{owner}/{repo}/pulls/6/comments'),
        );
      },
    );
  });

  group('replyToFinding', () {
    bool listing(String e, List<String> a) =>
        a.contains('api') && !a.contains('POST');

    String comments(List<(int, String)> rows) =>
        '${<String>[
          for (final (int id, String body) in rows) jsonEncode(<Object>[id, body]),
        ].join('\n')}\n';

    test("replies under the finding's top-level comment", () async {
      shell.on(
        listing,
        ProcResult(
          0,
          comments(<(int, String)>[
            (11, '**S10 · convention** — other'),
            (12, '**S1 · convention** — x\n\nbody'),
            (13, '**S1 · convention** — y'),
          ]),
          '',
        ),
      );
      await gh.replyToFinding(6, 'S1', 'Not fixed by the agent');
      final List<dynamic> list = shell.calls.first.$2;
      expect(list, contains('repos/{owner}/{repo}/pulls/6/comments'));
      expect(
        list[list.indexOf('--jq') + 1],
        contains('in_reply_to_id == null'),
        reason: 'a reply that quotes the finding is not the finding',
      );
      final List<dynamic> post = shell.calls.last.$2;
      expect(
        post,
        contains('repos/{owner}/{repo}/pulls/6/comments/12/replies'),
      );
      expect(post, containsAllInOrder(<dynamic>['--method', 'POST']));
      final Map<String, Object?> sent =
          jsonDecode(shell.inputs.last!) as Map<String, Object?>;
      expect(sent['body'], startsWith('Not fixed by the agent'));
    });

    test('S1 is not matched by S10', () async {
      shell.on(
        listing,
        ProcResult(
          0,
          comments(<(int, String)>[(11, '**S10 · convention** — other')]),
          '',
        ),
      );
      await gh.replyToFinding(6, 'S1', 'text');
      expect(
        shell.calls.last.$2,
        containsAllInOrder(<dynamic>['pr', 'comment', '6']),
      );
    });

    test('with no inline comment it comments on the PR', () async {
      shell.on(listing, const ProcResult(0, '', ''));
      await gh.replyToFinding(6, 'S1', 'text');
      expect(
        shell.calls.last.$2,
        containsAllInOrder(<dynamic>['pr', 'comment', '6']),
      );
      expect(shell.inputs.last, startsWith('text'));
    });
  });

  test('a PR is ready when open and not a draft', () {
    expect(const PullRequest(1, 'u', 'OPEN').ready, isTrue);
    expect(const PullRequest(1, 'u', 'OPEN', isDraft: true).ready, isFalse);
    expect(const PullRequest(1, 'u', 'MERGED').ready, isFalse);
    expect(const PullRequest(1, 'u', 'CLOSED').ready, isFalse);
  });
}
