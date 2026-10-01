import 'package:agentctl/src/orchestrator/github.dart';

/// The in-memory [GitHub] of the tests: PRs keyed by head branch, every write
/// logged in [events].
class FakeGitHub implements GitHub {
  final prs = <String, PullRequest>{};
  final events = <String>[];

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

  @override
  Future<PullRequest?> findPr({required String head, String? base}) async {
    final pr = prs[head];
    return pr != null && (base == null || pr.base == base) ? pr : null;
  }

  @override
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) async {
    events.add('createPr $head');
    return prs[head] = PullRequest(
      prs.length + 1,
      'https://pr/$head',
      'OPEN',
      isDraft: true,
      base: base,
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
    if (addLabels.isNotEmpty) events.add('labels $addLabels');
    if (base != null) {
      final head = prs.keys.firstWhere((h) => prs[h]!.number == number);
      final pr = prs[head]!;
      prs[head] = PullRequest(
        pr.number,
        pr.url,
        pr.state,
        isDraft: pr.isDraft,
        base: base,
        headOid: pr.headOid,
      );
      events.add('retarget $number $base');
    }
  }

  @override
  Future<void> markReady(int number) async => events.add('ready');

  @override
  Future<void> commentPr(int number, String body) async =>
      events.add('comment ${body.split('\n').first}');

  @override
  Future<void> commentIssue(int number, String body) async {
    events.add('commentIssue $number');
    issueComments.putIfAbsent(number, () => []).add(body);
  }

  @override
  Future<void> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async => events.add('review ${comments.length}');

  @override
  Future<Issue?> findIssue(String titlePrefix) async {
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
    events.add('issue $title');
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
  Future<Issue> issue(int number) async =>
      issues[number] ?? Issue(number, '', 'OPEN');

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
  Future<void> addSubIssue(int parent, int child) async {}

  @override
  Future<void> closeIssue(int number, {String? comment}) async =>
      events.add('close $number');

  @override
  Future<void> ensureLabel(
    String name,
    String color,
    String description,
  ) async {}
}
