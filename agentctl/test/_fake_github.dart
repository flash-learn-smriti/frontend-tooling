import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/result.dart';

/// The in-memory [GitHub] of the tests: PRs keyed by head branch, every write
/// logged in [events].
class FakeGitHub implements GitHub {
  final prs = <String, PullRequest>{};
  final events = <String>[];

  /// Every method called, reads included: a run that must not touch GitHub
  /// leaves this empty.
  final calls = <String>[];

  /// Every text a write sent to GitHub (bodies, titles, comments), in order.
  final posted = <String>[];

  /// Issue → the bodies of the comments [commentIssue] posted.
  final issueComments = <int, List<String>>{};

  /// Issues by number (title, body, milestone) for [issue] and [milestoneIssues].
  final issues = <int, Issue>{};
  final milestones = <int, Milestone>{};

  /// Blocked issue → the issues blocking it.
  final blockedByLinks = <int, Set<int>>{};

  /// Issues [findIssue] returns, keyed by the title prefix asked for; else the
  /// first of [issues] whose title starts with it.
  final issuesByTitle = <String, Issue>{};

  String defaultBranchName = 'main';

  /// Method name → how many of its next calls throw [failure], as `gh` does
  /// once its own retries are spent (an [InfraFailure]) or at once (a plain
  /// [GateError]).
  final failures = <String, int>{};
  Object failure = GateError('network down', transient: true);

  /// The methods called under [InfraRetry.display], in order.
  final displayed = <String>[];

  void _call(String method) {
    calls.add(method);
    if (InfraRetry.inDisplay) displayed.add(method);
    final left = failures[method] ?? 0;
    if (left <= 0) return;
    failures[method] = left - 1;
    throw failure;
  }

  /// Called per issue a PR newly links, like the board's "Pull request
  /// linked to issue" workflow.
  void Function(int pr, int issue)? onLink;

  /// Sub-issue links [addSubIssue] made: parent → children.
  final subIssues = <int, Set<int>>{};

  /// Replaces the PR numbered [number], whatever its head.
  void _updatePr(int number, PullRequest Function(PullRequest pr) update) {
    for (final e in prs.entries.toList()) {
      if (e.value.number == number) prs[e.key] = update(e.value);
    }
  }

  PullRequest _copy(
    PullRequest pr, {
    bool? isDraft,
    String? base,
    String? body,
    List<int>? linkedIssues,
  }) => PullRequest(
    pr.number,
    pr.url,
    pr.state,
    isDraft: isDraft ?? pr.isDraft,
    base: base ?? pr.base,
    headOid: pr.headOid,
    body: body ?? pr.body,
    linkedIssues: linkedIssues ?? pr.linkedIssues,
  );

  @override
  Future<PullRequest?> findPr({required String head, String? base}) async {
    _call('findPr');
    final pr = prs[head];
    return pr != null && (base == null || pr.base == base) ? pr : null;
  }

  @override
  Future<Map<String, PullRequest>> findPrs({required String headPrefix}) async {
    _call('findPrs');
    return {
      for (final e in prs.entries)
        if (e.key.startsWith(headPrefix)) e.key: e.value,
    };
  }

  @override
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) async {
    _call('createPr');
    events.add('createPr $head');
    posted.addAll([title, body]);
    return prs[head] = PullRequest(
      prs.length + 1,
      'https://pr/$head',
      'OPEN',
      isDraft: true,
      base: base,
      body: body,
    );
  }

  @override
  Future<void> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  }) async {
    _call('editPr');
    if (addLabels.isNotEmpty) events.add('labels $addLabels');
    if (body != null) {
      posted.add(body);
      _updatePr(number, (pr) => _copy(pr, body: body));
    }
    if (base != null) {
      // Like GitHub: a closing keyword links once the PR targets the default
      // branch, and the link stays.
      _updatePr(number, (pr) {
        final linked = {
          ...pr.linkedIssues,
          if (base == defaultBranchName)
            for (final m in RegExp(r'Closes #(\d+)').allMatches(pr.body))
              int.parse(m[1]!),
        }.toList();
        for (final issue in linked) {
          if (!pr.linkedIssues.contains(issue)) onLink?.call(pr.number, issue);
        }
        return _copy(pr, base: base, linkedIssues: linked);
      });
      events.add('retarget $number $base');
    }
  }

  @override
  Future<void> markReady(int number) async {
    _call('markReady');
    events.add('ready $number');
    _updatePr(number, (pr) => _copy(pr, isDraft: false));
  }

  @override
  Future<String> defaultBranch() async {
    calls.add('defaultBranch');
    return defaultBranchName;
  }

  @override
  Future<void> commentPr(int number, String body) async {
    _call('commentPr');
    events.add('comment ${body.split('\n').first}');
    posted.add(body);
  }

  @override
  Future<void> commentIssue(int number, String body) async {
    _call('commentIssue');
    events.add('commentIssue $number');
    posted.add(body);
    issueComments.putIfAbsent(number, () => []).add(body);
  }

  @override
  Future<void> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async {
    _call('review');
    events.add('review ${comments.length}');
    posted.addAll([body, for (final c in comments) c.body]);
    for (final c in comments) {
      if (dropInlineComments > 0) {
        dropInlineComments--;
      } else {
        inlineComments.add(c.body);
      }
    }
  }

  /// Finding id → the replies [replyToFinding] posted under its comment.
  final replies = <(String, String)>[];

  @override
  Future<void> replyToFinding(int number, String id, String body) async {
    _call('replyToFinding');
    events.add('reply $id');
    posted.add(body);
    replies.add((id, body));
  }

  /// What [reviewComments] answers; by default the bodies [review] posted
  /// inline, in order.
  final inlineComments = <String>[];

  /// How many of the next inline comments GitHub accepts but never shows.
  int dropInlineComments = 0;

  @override
  Future<List<String>> reviewComments(int number) async {
    _call('reviewComments');
    return [...inlineComments];
  }

  @override
  Future<Issue?> findIssue(String titlePrefix) async {
    calls.add('findIssue');
    final named = issuesByTitle[titlePrefix];
    if (named != null) return named;
    for (final i in issues.values) {
      if (i.title.startsWith(titlePrefix)) return i;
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
    _call('createIssue');
    events.add('issue $title');
    posted.addAll([title, body]);
    final number = issues.keys.fold(98, (a, b) => a > b ? a : b) + 1;
    return issues[number] = Issue(
      number,
      'https://issue/$number',
      'OPEN',
      title: title,
      body: body,
    );
  }

  @override
  Future<Issue> issue(int number) async {
    _call('issue');
    return issues[number] ?? Issue(number, '', 'OPEN');
  }

  @override
  Future<void> editIssue(int number, {required String body}) async {
    _call('editIssue');
    events.add('editIssue $number');
    posted.add(body);
    final i = issues[number] ?? Issue(number, '', 'OPEN');
    issues[number] = Issue(
      i.number,
      i.url,
      i.state,
      title: i.title,
      body: body,
      milestone: i.milestone,
      milestoneNumber: i.milestoneNumber,
    );
  }

  @override
  Future<Milestone?> findMilestone(String title) async {
    for (final m in milestones.values) {
      if (m.title == title) return m;
    }
    return null;
  }

  @override
  Future<Milestone> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) async {
    events.add('createMilestone $title');
    final number = milestones.length + 1;
    return milestones[number] = Milestone(
      number,
      title,
      description: description,
      dueOn: dueOn,
    );
  }

  @override
  Future<void> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  }) async {
    events.add('updateMilestone $number');
    final m = milestones[number]!;
    milestones[number] = Milestone(
      number,
      m.title,
      description: description ?? m.description,
      dueOn: dueOn ?? m.dueOn,
    );
  }

  @override
  Future<List<Issue>> milestoneIssues(String title) async => [
    for (final i in issues.values)
      if (i.milestone == title) i,
  ];

  @override
  Future<void> closeMilestone(int number) async {
    events.add('closeMilestone $number');
    final m = milestones[number]!;
    milestones[number] = Milestone(
      number,
      m.title,
      description: m.description,
      dueOn: m.dueOn,
      open: false,
    );
  }

  @override
  Future<void> setMilestone(int issueOrPr, int milestone) async {
    events.add('setMilestone $issueOrPr $milestone');
    final i = issues[issueOrPr];
    final m = milestones[milestone];
    if (i == null || m == null) return;
    issues[issueOrPr] = Issue(
      i.number,
      i.url,
      i.state,
      title: i.title,
      body: i.body,
      milestone: m.title,
      milestoneNumber: m.number,
    );
  }

  @override
  Future<List<Issue>> blockedBy(int issue) async => [
    for (final n in blockedByLinks[issue] ?? const <int>{})
      issues[n] ?? Issue(n, '', 'OPEN'),
  ];

  @override
  Future<void> addBlockedBy(int issue, int blocker) async {
    events.add('addBlockedBy $issue $blocker');
    blockedByLinks.putIfAbsent(issue, () => {}).add(blocker);
  }

  @override
  Future<void> addSubIssue(int parent, int child) async =>
      subIssues.putIfAbsent(parent, () => {}).add(child);

  @override
  Future<void> closeIssue(int number, {String? comment}) async {
    events.add('close $number');
    final i = issues[number];
    if (i == null) return;
    issues[number] = Issue(
      i.number,
      i.url,
      'CLOSED',
      title: i.title,
      body: i.body,
      milestone: i.milestone,
      milestoneNumber: i.milestoneNumber,
    );
  }

  @override
  Future<void> ensureLabel(
    String name,
    String color,
    String description,
  ) async {}
}
