import 'dart:convert';

import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/shell.dart';
import 'package:test/test.dart';

import '_recording_shell.dart';

String _pr(
  int number,
  String state, {
  String base = 'feat-t',
  String oid = '',
}) => jsonEncode({
  'number': number,
  'url': 'https://pr/$number',
  'state': state,
  'isDraft': false,
  'baseRefName': base,
  'headRefOid': oid,
});

void main() {
  late RecordingShell shell;
  late GhCli gh;
  setUp(() {
    shell = RecordingShell();
    gh = GhCli(shell, '/w');
  });

  group('findPr', () {
    test('asks gh for baseRefName and headRefOid and maps them', () async {
      shell.on(
        (e, a) => a.contains('list'),
        ProcResult(
          0,
          '[${_pr(7, 'OPEN', base: 'feat-t--01', oid: 'abc')}]',
          '',
        ),
      );
      final pr = await gh.findPr(head: 'feat-t--02', base: 'feat-t--01');
      final args = shell.calls.single.$2;
      expect(args, containsAllInOrder(['--head', 'feat-t--02']));
      expect(args, containsAllInOrder(['--base', 'feat-t--01']));
      expect(
        args[args.indexOf('--json') + 1],
        allOf(contains('baseRefName'), contains('headRefOid')),
      );
      expect(pr!.base, 'feat-t--01');
      expect(pr.headOid, 'abc');
    });

    test("without a base lists the head's PRs across every base", () async {
      shell.on(
        (e, a) => a.contains('list'),
        ProcResult(
          0,
          '[${_pr(3, 'CLOSED', base: 'dev')}, ${_pr(4, 'OPEN', base: 'feat-t')}]',
          '',
        ),
      );
      final pr = await gh.findPr(head: 'feat-t--01');
      expect(shell.calls.single.$2, isNot(contains('--base')));
      expect(pr!.number, 4);
    });
  });

  test('findPr maps the body and the linked issues', () async {
    shell.on(
      (e, a) => a.contains('list'),
      ProcResult(
        0,
        jsonEncode([
          {
            ...jsonDecode(_pr(7, 'OPEN')) as Map<String, Object?>,
            'body': 'Closes #8',
            'closingIssuesReferences': [
              {'number': 8},
            ],
          },
        ]),
        '',
      ),
    );
    final pr = await gh.findPr(head: 'feat-t--01');
    final args = shell.calls.single.$2;
    expect(
      args[args.indexOf('--json') + 1],
      allOf(contains('body'), contains('closingIssuesReferences')),
    );
    expect(pr!.body, 'Closes #8');
    expect(pr.linkedIssues, [8]);
  });

  test('defaultBranch asks gh once', () async {
    shell.on((e, a) => a.contains('view'), const ProcResult(0, 'main\n', ''));
    expect(await gh.defaultBranch(), 'main');
    expect(await gh.defaultBranch(), 'main');
    expect(shell.calls, hasLength(1));
  });

  test('editIssue passes the body as a file', () async {
    await gh.editIssue(8, body: 'x');
    expect(
      shell.calls.single.$2,
      containsAllInOrder(['issue', 'edit', '8', '--body-file']),
    );
  });

  test('closeMilestone patches its state to closed', () async {
    await gh.closeMilestone(3);
    expect(
      shell.calls.single.$2,
      containsAllInOrder([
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
      containsAllInOrder(['pr', 'edit', '7', '--base', 'feat-t']),
    );
  });

  group('milestones and dependencies', () {
    bool hasPath(List<String> a, String suffix) =>
        a.any((x) => x.startsWith('repos/{owner}/{repo}/$suffix'));

    test('issue reads title, body and milestone', () async {
      shell.on(
        (e, a) => a.contains('view'),
        ProcResult(
          0,
          jsonEncode({
            'number': 12,
            'url': 'https://issue/12',
            'state': 'OPEN',
            'title': 'T',
            'body': 'B',
            'milestone': {'number': 3, 'title': 'M1'},
          }),
          '',
        ),
      );
      final issue = await gh.issue(12);
      final args = shell.calls.single.$2;
      expect(args, containsAllInOrder(['issue', 'view', '12', '--json']));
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
        (e, a) => a.contains('view'),
        ProcResult(
          0,
          jsonEncode({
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
      final issue = await gh.issue(12);
      expect(issue.milestone, isNull);
      expect(issue.milestoneNumber, isNull);
    });

    test(
      'findMilestone matches the exact title across open and closed milestones',
      () async {
        shell.on(
          (e, a) => hasPath(a, 'milestones?'),
          ProcResult(
            0,
            jsonEncode([
              {'number': 1, 'title': 'M10', 'description': '', 'due_on': null},
              {
                'number': 2,
                'title': 'M1',
                'description': 'd',
                'due_on': '2026-10-05T00:00:00Z',
              },
            ]),
            '',
          ),
        );
        final m = await gh.findMilestone('M1');
        expect(shell.calls.single.$2, [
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
        (e, a) => a.contains('POST'),
        ProcResult(
          0,
          jsonEncode({
            'number': 4,
            'title': 'M',
            'description': 'D',
            'due_on': '2026-10-05T00:00:00Z',
          }),
          '',
        ),
      );
      final m = await gh.createMilestone(
        'M',
        description: 'D',
        dueOn: DateTime.utc(2026, 10, 5),
      );
      expect(
        shell.calls.single.$2,
        containsAllInOrder([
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
        (e, a) => a.contains('POST'),
        ProcResult(0, jsonEncode({'number': 4, 'title': 'M'}), ''),
      );
      await gh.createMilestone('M');
      expect(shell.calls.single.$2.join(' '), isNot(contains('due_on')));
    });

    test('updateMilestone patches only what is given', () async {
      await gh.updateMilestone(4, dueOn: DateTime.utc(2026, 10, 9));
      expect(shell.calls.single.$2, [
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
        (e, a) => a.contains('list'),
        ProcResult(
          0,
          jsonEncode([
            {
              'number': 5,
              'url': 'u',
              'state': 'CLOSED',
              'title': 'F',
              'body': 'b',
              'milestone': {'number': 4, 'title': 'M'},
            },
          ]),
          '',
        ),
      );
      final issues = await gh.milestoneIssues('M');
      expect(
        shell.calls.single.$2,
        containsAllInOrder([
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
        expect(shell.calls.single.$2, [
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
      shell.on(
        (e, a) =>
            hasPath(a, 'issues/8/dependencies/blocked_by') &&
            !a.contains('POST'),
        const ProcResult(0, '[]', ''),
      );
      shell.on((e, a) => a.contains('--jq'), const ProcResult(0, '777\n', ''));
      await gh.addBlockedBy(8, 3);
      final post = shell.calls.last.$2;
      expect(post, [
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
        (e, a) => hasPath(a, 'issues/8/dependencies/blocked_by'),
        ProcResult(
          0,
          jsonEncode([
            {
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
        shell.calls.where((c) => c.$2.contains('POST')),
        isEmpty,
        reason: 'the existing link is read first, never re-posted',
      );
    });

    test('addSubIssue ignores a child already under the parent', () async {
      shell.on(
        (e, a) => hasPath(a, 'issues/1/sub_issues'),
        ProcResult(
          0,
          jsonEncode([
            {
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
        shell.calls.where((c) => c.$2.contains('POST')),
        isEmpty,
        reason: 'the existing child is read first, never re-posted',
      );
    });

    test("addSubIssue posts the child's numeric id to sub_issues", () async {
      shell.on(
        (e, a) => hasPath(a, 'issues/1/sub_issues') && !a.contains('POST'),
        const ProcResult(0, '[]', ''),
      );
      shell.on((e, a) => a.contains('--jq'), const ProcResult(0, '555\n', ''));
      await gh.addSubIssue(1, 5);
      expect(shell.calls.last.$2, [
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
        (e, a) => hasPath(a, 'issues/8/dependencies/blocked_by'),
        ProcResult(
          0,
          jsonEncode([
            {
              'number': 3,
              'html_url': 'https://issue/3',
              'state': 'open',
              'title': 'A',
              'body': 'x',
            },
            {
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
      final blockers = await gh.blockedBy(8);
      expect(blockers.map((b) => b.number), [3, 4]);
      expect(blockers[0].open, isTrue);
      expect(blockers[1].open, isFalse);
      expect(blockers[0].url, 'https://issue/3');
    });
  });

  test('a PR is ready when open and not a draft', () {
    expect(const PullRequest(1, 'u', 'OPEN').ready, isTrue);
    expect(const PullRequest(1, 'u', 'OPEN', isDraft: true).ready, isFalse);
    expect(const PullRequest(1, 'u', 'MERGED').ready, isFalse);
    expect(const PullRequest(1, 'u', 'CLOSED').ready, isFalse);
  });
}
