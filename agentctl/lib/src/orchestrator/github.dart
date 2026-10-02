import 'dart:convert';
import 'dart:io';

import '../result.dart';
import '../shell.dart';

class PullRequest {
  const PullRequest(
    this.number,
    this.url,
    this.state, {
    this.isDraft = false,
    this.base = '',
    this.headOid = '',
    this.body = '',
    this.linkedIssues = const [],
  });

  final int number;
  final String url;

  /// `OPEN`, `CLOSED` or `MERGED`.
  final String state;
  final bool isDraft;

  /// `baseRefName`: the branch the PR targets.
  final String base;

  /// `headRefOid`: the commit the PR's branch points at.
  final String headOid;
  final String body;

  /// The issues in the PR's Development panel (`closingIssuesReferences`).
  final List<int> linkedIssues;

  bool get merged => state == 'MERGED';
  bool get ready => state == 'OPEN' && !isDraft;
}

class Issue {
  const Issue(
    this.number,
    this.url,
    this.state, {
    this.title = '',
    this.body = '',
    this.milestone,
    this.milestoneNumber,
  });

  final int number;
  final String url;

  /// `OPEN` or `CLOSED`.
  final String state;
  final String title;
  final String body;

  /// The milestone's title, null when the issue has none.
  final String? milestone;
  final int? milestoneNumber;

  bool get open => state == 'OPEN';
}

class Milestone {
  const Milestone(
    this.number,
    this.title, {
    this.description = '',
    this.dueOn,
    this.open = true,
  });

  final int number;
  final String title;
  final String description;
  final bool open;

  /// Midnight UTC of the due date; compare by date only.
  final DateTime? dueOn;
}

/// An inline review comment on the new side of a PR's diff.
class ReviewComment {
  const ReviewComment(this.path, this.line, this.body);

  final String path;
  final int line;
  final String body;
}

/// Everything the workflow does on GitHub. Only the orchestrator talks to
/// GitHub; agents have no `gh` and no network route to it.
abstract interface class GitHub {
  Future<PullRequest?> findPr({required String head, String? base});
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  });
  Future<void> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  });
  Future<void> markReady(int number);

  /// The branch keywords like `Closes #N` link a PR from.
  Future<String> defaultBranch();
  Future<void> commentPr(int number, String body);
  Future<void> commentIssue(int number, String body);

  /// A `COMMENT` review; comments GitHub rejects (a line outside the diff)
  /// are folded into the review body instead.
  Future<void> review(int number, String body, List<ReviewComment> comments);

  Future<Issue?> findIssue(String titlePrefix);
  Future<Issue> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  });
  Future<Issue> issue(int number);
  Future<void> editIssue(int number, {required String body});
  Future<Milestone?> findMilestone(String title);
  Future<Milestone> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  });
  Future<void> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  });
  Future<List<Issue>> milestoneIssues(String title);
  Future<void> closeMilestone(int number);

  /// Works for a PR too; [milestone] is the milestone's number.
  Future<void> setMilestone(int issueOrPr, int milestone);
  Future<List<Issue>> blockedBy(int issue);
  Future<void> addBlockedBy(int issue, int blocker);
  Future<void> addSubIssue(int parent, int child);
  Future<void> closeIssue(int number, {String? comment});
  Future<void> ensureLabel(String name, String color, String description);
}

/// Runs `gh`; a literal `@INPUT` arg is replaced by a temp file holding
/// [input]. A failure throws [GateError]; returns trimmed stdout.
Future<String> runGh(
  Shell shell,
  String cwd,
  List<String> args, {
  String? input,
}) async {
  final ProcResult r;
  if (input == null) {
    r = await shell.run('gh', args, cwd: cwd);
  } else {
    final file = File(
      '${Directory.systemTemp.createTempSync('agentctl_gh_').path}/in',
    )..writeAsStringSync(input);
    try {
      r = await shell.run('gh', [
        ...args.map((a) => a == '@INPUT' ? file.path : a),
      ], cwd: cwd);
    } finally {
      file.parent.deleteSync(recursive: true);
    }
  }
  if (!r.ok) {
    throw GateError('gh ${args.take(3).join(' ')} failed: ${r.output}');
  }
  return r.stdout.trim();
}

class GhCli implements GitHub {
  GhCli(this.shell, this.cwd);

  final Shell shell;
  final String cwd;

  Future<String> _gh(List<String> args, {String? input}) =>
      runGh(shell, cwd, args, input: input);

  PullRequest _pr(Map<String, Object?> j) => PullRequest(
    (j['number']! as num).toInt(),
    '${j['url']}',
    '${j['state']}',
    isDraft: j['isDraft'] == true,
    base: '${j['baseRefName'] ?? ''}',
    headOid: '${j['headRefOid'] ?? ''}',
    body: '${j['body'] ?? ''}',
    linkedIssues: [
      for (final i
          in ((j['closingIssuesReferences'] as List?) ?? const [])
              .cast<Map<String, Object?>>())
        (i['number']! as num).toInt(),
    ],
  );

  @override
  Future<PullRequest?> findPr({required String head, String? base}) async {
    final out = await _gh([
      'pr',
      'list',
      '--head',
      head,
      if (base != null) ...['--base', base],
      '--state',
      'all',
      '--json',
      'number,url,state,isDraft,baseRefName,headRefOid,body,'
          'closingIssuesReferences',
    ]);
    final list = (jsonDecode(out) as List).cast<Map<String, Object?>>();
    if (list.isEmpty) return null;
    // Prefer an open or merged PR over a closed one.
    list.sort(
      (a, b) => ('${a['state']}' == 'CLOSED' ? 1 : 0).compareTo(
        '${b['state']}' == 'CLOSED' ? 1 : 0,
      ),
    );
    return _pr(list.first);
  }

  @override
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) async {
    await _gh([
      'pr',
      'create',
      '--head',
      head,
      '--base',
      base,
      '--title',
      title,
      '--body-file',
      '@INPUT',
      if (draft) '--draft',
    ], input: body);
    return (await findPr(head: head, base: base))!;
  }

  @override
  Future<void> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  }) async {
    if (body == null &&
        addLabels.isEmpty &&
        removeLabels.isEmpty &&
        base == null) {
      return;
    }
    await _gh([
      'pr',
      'edit',
      '$number',
      if (body != null) ...['--body-file', '@INPUT'],
      for (final l in addLabels) ...['--add-label', l],
      for (final l in removeLabels) ...['--remove-label', l],
      if (base != null) ...['--base', base],
    ], input: body);
  }

  @override
  Future<void> markReady(int number) async {
    await _gh(['pr', 'ready', '$number']);
  }

  String? _defaultBranch;

  @override
  Future<String> defaultBranch() async => _defaultBranch ??= await _gh([
    'repo',
    'view',
    '--json',
    'defaultBranchRef',
    '--jq',
    '.defaultBranchRef.name',
  ]);

  @override
  Future<void> commentPr(int number, String body) async {
    await _gh([
      'pr',
      'comment',
      '$number',
      '--body-file',
      '@INPUT',
    ], input: body);
  }

  @override
  Future<void> commentIssue(int number, String body) async {
    await _gh([
      'issue',
      'comment',
      '$number',
      '--body-file',
      '@INPUT',
    ], input: body);
  }

  @override
  Future<void> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async {
    Future<void> post(String text, List<ReviewComment> inline) => _gh(
      [
        'api',
        'repos/{owner}/{repo}/pulls/$number/reviews',
        '--method',
        'POST',
        '--input',
        '@INPUT',
      ],
      input: jsonEncode({
        'event': 'COMMENT',
        'body': text,
        'comments': [
          for (final c in inline)
            {'path': c.path, 'line': c.line, 'side': 'RIGHT', 'body': c.body},
        ],
      }),
    );
    try {
      await post(body, comments);
    } on GateError {
      final folded = [
        body,
        for (final c in comments) '---\n**`${c.path}:${c.line}`**\n\n${c.body}',
      ].join('\n\n');
      await post(folded, const []);
    }
  }

  @override
  Future<Issue?> findIssue(String titlePrefix) async {
    final out = await _gh([
      'issue',
      'list',
      '--state',
      'all',
      '--search',
      '"$titlePrefix" in:title',
      '--json',
      'number,url,state,title',
      '--limit',
      '50',
    ]);
    for (final j in (jsonDecode(out) as List).cast<Map<String, Object?>>()) {
      if ('${j['title']}'.startsWith(titlePrefix)) {
        return Issue(
          (j['number']! as num).toInt(),
          '${j['url']}',
          '${j['state']}',
        );
      }
    }
    return null;
  }

  @override
  Future<Issue> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  }) async {
    final url = await _gh([
      'issue',
      'create',
      '--title',
      title,
      '--body-file',
      '@INPUT',
      for (final l in labels) ...['--label', l],
      if (assignMe) ...['--assignee', '@me'],
    ], input: body);
    final number = int.parse(url.split('/').last);
    return Issue(number, url, 'OPEN');
  }

  Issue _issue(Map<String, Object?> j) {
    final milestone = j['milestone'] as Map<String, Object?>?;
    return Issue(
      (j['number']! as num).toInt(),
      '${j['url'] ?? j['html_url'] ?? ''}',
      '${j['state']}'.toUpperCase(),
      title: '${j['title'] ?? ''}',
      body: '${j['body'] ?? ''}',
      milestone: milestone == null ? null : '${milestone['title']}',
      milestoneNumber: (milestone?['number'] as num?)?.toInt(),
    );
  }

  Milestone _milestone(Map<String, Object?> j) => Milestone(
    (j['number']! as num).toInt(),
    '${j['title']}',
    description: '${j['description'] ?? ''}',
    dueOn: j['due_on'] == null ? null : DateTime.parse('${j['due_on']}'),
    open: j['state'] != 'closed',
  );

  /// `YYYY-MM-DDT00:00:00Z`, the only shape GitHub accepts for `due_on`.
  String _dueOn(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}T00:00:00Z';

  static const _issueFields = 'number,url,state,title,body,milestone';

  @override
  Future<Issue> issue(int number) async => _issue(
    jsonDecode(await _gh(['issue', 'view', '$number', '--json', _issueFields]))
        as Map<String, Object?>,
  );

  @override
  Future<void> editIssue(int number, {required String body}) async {
    await _gh([
      'issue',
      'edit',
      '$number',
      '--body-file',
      '@INPUT',
    ], input: body);
  }

  @override
  Future<Milestone?> findMilestone(String title) async {
    final out = await _gh([
      'api',
      'repos/{owner}/{repo}/milestones?state=all&per_page=100',
    ]);
    for (final j in (jsonDecode(out) as List).cast<Map<String, Object?>>()) {
      if (j['title'] == title) return _milestone(j);
    }
    return null;
  }

  @override
  Future<Milestone> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) async => _milestone(
    jsonDecode(
      await _gh([
        'api',
        '-X',
        'POST',
        'repos/{owner}/{repo}/milestones',
        '-f',
        'title=$title',
        '-f',
        'description=$description',
        if (dueOn != null) ...['-f', 'due_on=${_dueOn(dueOn)}'],
      ]),
    ) as Map<String, Object?>,
  );

  @override
  Future<void> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  }) async {
    if (description == null && dueOn == null) return;
    await _gh([
      'api',
      '-X',
      'PATCH',
      'repos/{owner}/{repo}/milestones/$number',
      if (description != null) ...['-f', 'description=$description'],
      if (dueOn != null) ...['-f', 'due_on=${_dueOn(dueOn)}'],
    ]);
  }

  @override
  Future<List<Issue>> milestoneIssues(String title) async {
    final out = await _gh([
      'issue',
      'list',
      '--milestone',
      title,
      '--state',
      'all',
      '--json',
      _issueFields,
      '--limit',
      '200',
    ]);
    return [
      for (final j in (jsonDecode(out) as List).cast<Map<String, Object?>>())
        _issue(j),
    ];
  }

  @override
  Future<void> closeMilestone(int number) async {
    await _gh([
      'api',
      '-X',
      'PATCH',
      'repos/{owner}/{repo}/milestones/$number',
      '-f',
      'state=closed',
    ]);
  }

  @override
  Future<void> setMilestone(int issueOrPr, int milestone) async {
    await _gh([
      'api',
      '-X',
      'PATCH',
      'repos/{owner}/{repo}/issues/$issueOrPr',
      '-F',
      'milestone=$milestone',
    ]);
  }

  @override
  Future<List<Issue>> blockedBy(int issue) async {
    final out = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$issue/dependencies/blocked_by',
    ]);
    return [
      for (final j in (jsonDecode(out) as List).cast<Map<String, Object?>>())
        _issue(j),
    ];
  }

  @override
  Future<void> addBlockedBy(int issue, int blocker) async {
    if ((await blockedBy(issue)).any((b) => b.number == blocker)) return;
    final id = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$blocker',
      '--jq',
      '.id',
    ]);
    await _gh([
      'api',
      '-X',
      'POST',
      'repos/{owner}/{repo}/issues/$issue/dependencies/blocked_by',
      '-F',
      'issue_id=$id',
    ]);
  }

  @override
  Future<void> addSubIssue(int parent, int child) async {
    final out = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$parent/sub_issues',
    ]);
    final linked = (jsonDecode(out) as List).cast<Map<String, Object?>>();
    if (linked.any((j) => j['number'] == child)) return;
    final id = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$child',
      '--jq',
      '.id',
    ]);
    await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$parent/sub_issues',
      '--method',
      'POST',
      '-F',
      'sub_issue_id=$id',
    ]);
  }

  @override
  Future<void> closeIssue(int number, {String? comment}) async {
    await _gh([
      'issue',
      'close',
      '$number',
      if (comment != null) ...['--comment', comment],
    ]);
  }

  @override
  Future<void> ensureLabel(
    String name,
    String color,
    String description,
  ) async {
    await _gh([
      'label',
      'create',
      name,
      '--color',
      color,
      '--description',
      description,
      '--force',
    ]);
  }
}

/// Labels the workflow sets on chain PRs, and the spec-defect issue label.
const workflowLabels = {
  'agent:running': ('1D76DB', 'An agentctl chain run is in progress'),
  'agent:halted': ('D93F0B', 'The chain run halted and needs a human'),
  'agent:ready': ('0E8A16', 'The chain run finished; ready for review'),
  'spec-defect': ('B60205', 'The plan or requirements are wrong'),
};
