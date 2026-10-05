import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../result.dart';
import '../shell.dart';
import 'retry.dart';
import 'state_file.dart';

class PullRequest {
  const PullRequest(
    this.number,
    this.url,
    this.state, {
    this.isDraft = false,
    this.base = '',
    this.head = '',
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

  /// `headRefName`: the PR's branch; empty when the query did not ask.
  final String head;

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

  /// One query for every PR whose head branch starts with [headPrefix], keyed
  /// by head branch; an open or merged PR wins over a closed one of the same
  /// branch.
  Future<Map<String, PullRequest>> findPrs({required String headPrefix});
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

  /// The bodies of the inline comments on PR [number]'s diff.
  Future<List<String>> reviewComments(int number);

  /// A reply under the inline comment of review finding [id] on PR [number]
  /// (the one whose body starts `**<id> ·`); a PR comment when none shows.
  Future<void> replyToFinding(int number, String id, String body);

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
/// [input]. A failure throws [GateError], [GateError.transient] when the
/// output reads like a network or GitHub outage; with a [retry] such a failure
/// is tried again until its budget is spent ([InfraFailure]). Returns trimmed
/// stdout.
Future<String> runGh(
  Shell shell,
  String cwd,
  List<String> args, {
  String? input,
  InfraRetry? retry,
}) {
  Future<String> once() async {
    final ProcResult r;
    if (input == null) {
      r = await shell.run('gh', args, cwd: cwd);
    } else {
      final inputPath =
          '${Directory.systemTemp.createTempSync('agentctl_gh_').path}/in';
      writeAtomic(inputPath, input);
      final file = File(inputPath);
      try {
        r = await shell.run('gh', [
          ...args.map((a) => a == '@INPUT' ? file.path : a),
        ], cwd: cwd);
      } finally {
        file.parent.deleteSync(recursive: true);
      }
    }
    if (!r.ok) {
      throw GateError(
        'gh ${args.take(3).join(' ')} failed: ${r.output}',
        // The output only: an issue number in args may look like a 502.
        transient: transientText(r.output),
      );
    }
    return r.stdout.trim();
  }

  return retry == null
      ? once()
      : retry.run('gh ${args.take(3).join(' ')}', once);
}

typedef _Gh = Future<String> Function(List<String> args, {String? input});

class GhCli implements GitHub {
  /// Every call retries a transient failure under [retry] (30 minutes, real
  /// sleeps, unless given).
  GhCli(this.shell, this.cwd, {InfraRetry? retry})
    : _retry = retry ?? InfraRetry();

  final Shell shell;
  final String cwd;
  final InfraRetry _retry;

  Future<String> _gh(List<String> args, {String? input}) =>
      runGh(shell, cwd, args, input: input, retry: _retry);

  /// One try, for a call inside a [_retry] of its own.
  Future<String> _once(List<String> args, {String? input}) =>
      runGh(shell, cwd, args, input: input);

  static final _random = Random.secure();

  /// Ends a body that a retry must not post twice: unique per call, so a
  /// marker found on GitHub is always this call's own earlier try.
  static String _newMarker() {
    final nonce = [
      for (var i = 0; i < 6; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    return '<!-- agentctl:$nonce -->';
  }

  /// The `body` of every item `gh api <path>` lists, oldest first.
  Future<List<String>> _bodies(String path, _Gh run) async => [
    for (final line in const LineSplitter().convert(
      await run(['api', path, '--paginate', '--jq', '.[].body | @json']),
    ))
      if (line.trim().isNotEmpty) jsonDecode(line) as String,
  ];

  /// [post] once, then again after a transient failure, unless GitHub already
  /// holds [marker] in the bodies at [listPath]: the first try got through.
  Future<void> _postOnce(
    String what,
    String marker,
    String listPath,
    Future<void> Function() post,
  ) {
    var tried = false;
    return _retry.run(what, () async {
      if (tried &&
          (await _bodies(listPath, _once)).any((b) => b.contains(marker))) {
        return;
      }
      tried = true;
      await post();
    });
  }

  PullRequest _pr(Map<String, Object?> j) => PullRequest(
    (j['number']! as num).toInt(),
    '${j['url']}',
    '${j['state']}',
    isDraft: j['isDraft'] == true,
    base: '${j['baseRefName'] ?? ''}',
    head: '${j['headRefName'] ?? ''}',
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
  Future<PullRequest?> findPr({required String head, String? base}) =>
      _findPr(_gh, head: head, base: base);

  Future<PullRequest?> _findPr(
    _Gh run, {
    required String head,
    String? base,
  }) async {
    final out = await run([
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
  Future<Map<String, PullRequest>> findPrs({required String headPrefix}) async {
    final out = await _gh([
      'pr',
      'list',
      '--search',
      'head:$headPrefix',
      '--state',
      'all',
      '--limit',
      '200',
      '--json',
      'number,url,state,isDraft,baseRefName,headRefName,headRefOid,body,'
          'closingIssuesReferences',
    ]);
    final found = <String, PullRequest>{};
    for (final j in (jsonDecode(out) as List).cast<Map<String, Object?>>()) {
      final pr = _pr(j);
      // The search matches loosely; the prefix is the contract.
      if (!pr.head.startsWith(headPrefix)) continue;
      final known = found[pr.head];
      if (known == null || (known.state == 'CLOSED' && pr.state != 'CLOSED')) {
        found[pr.head] = pr;
      }
    }
    return found;
  }

  @override
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) {
    var tried = false;
    return _retry.run('gh pr create', () async {
      if (tried) {
        // The first try may have got through before the connection dropped.
        final made = await _findPr(_once, head: head, base: base);
        if (made != null) return made;
      }
      tried = true;
      await _once([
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
      return (await _findPr(_once, head: head, base: base))!;
    });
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

  /// A PR's conversation comments are its issue's.
  Future<void> _comment(String kind, int number, String body) {
    final marker = _newMarker();
    return _postOnce(
      'gh $kind comment',
      marker,
      'repos/{owner}/{repo}/issues/$number/comments',
      () => _once([
        kind,
        'comment',
        '$number',
        '--body-file',
        '@INPUT',
      ], input: '${body.trimRight()}\n\n$marker\n'),
    );
  }

  @override
  Future<void> commentPr(int number, String body) =>
      _comment('pr', number, body);

  @override
  Future<void> commentIssue(int number, String body) =>
      _comment('issue', number, body);

  @override
  Future<void> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async {
    Future<void> post(String text, List<ReviewComment> inline) {
      final marker = _newMarker();
      return _postOnce(
        'gh api reviews',
        marker,
        'repos/{owner}/{repo}/pulls/$number/reviews',
        () => _once(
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
            'body': '${text.trimRight()}\n\n$marker',
            'comments': [
              for (final c in inline)
                {
                  'path': c.path,
                  'line': c.line,
                  'side': 'RIGHT',
                  'body': c.body,
                },
            ],
          }),
        ),
      );
    }

    try {
      await post(body, comments);
    } on InfraFailure {
      // GitHub is unreachable, not unhappy with a line: folding would only
      // send the same post again.
      rethrow;
    } on GateError {
      final folded = [
        body,
        for (final c in comments) '---\n**`${c.path}:${c.line}`**\n\n${c.body}',
      ].join('\n\n');
      await post(folded, const []);
    }
  }

  @override
  Future<List<String>> reviewComments(int number) =>
      _bodies('repos/{owner}/{repo}/pulls/$number/comments', _gh);

  @override
  Future<void> replyToFinding(int number, String id, String body) async {
    final path = 'repos/{owner}/{repo}/pulls/$number/comments';
    // Top-level comments only: a reply quoting the finding is not it.
    final lines = const LineSplitter().convert(
      await _gh([
        'api',
        path,
        '--paginate',
        '--jq',
        '.[] | select(.in_reply_to_id == null) | [.id, .body] | @json',
      ]),
    );
    int? target;
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final [Object? commentId, Object? text] =
          jsonDecode(line) as List<Object?>;
      if ('$text'.startsWith('**$id ·')) {
        target = (commentId! as num).toInt();
        break;
      }
    }
    if (target == null) return commentPr(number, body);
    final marker = _newMarker();
    await _postOnce(
      'gh api reply',
      marker,
      path,
      () => _once([
        'api',
        '$path/$target/replies',
        '--method',
        'POST',
        '--input',
        '@INPUT',
      ], input: jsonEncode({'body': '${body.trimRight()}\n\n$marker'})),
    );
  }

  @override
  Future<Issue?> findIssue(String titlePrefix) => _findIssue(_gh, titlePrefix);

  Future<Issue?> _findIssue(_Gh run, String titlePrefix) async {
    final out = await run([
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
  }) {
    var tried = false;
    return _retry.run('gh issue create', () async {
      if (tried) {
        final made = await _findIssue(_once, title);
        if (made != null) return made;
      }
      tried = true;
      final url = await _once([
        'issue',
        'create',
        '--title',
        title,
        '--body-file',
        '@INPUT',
        for (final l in labels) ...['--label', l],
        if (assignMe) ...['--assignee', '@me'],
      ], input: body);
      return Issue(int.parse(url.split('/').last), url, 'OPEN');
    });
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
  'agent:deferred': (
    'C5DEF5',
    'The chain run left review findings for the human reviewer',
  ),
  'agent:overridden': (
    'FBCA04',
    'A human replaced a gate verdict in this chain: review it harder',
  ),
  'spec-defect': ('B60205', 'The plan or requirements are wrong'),
};
