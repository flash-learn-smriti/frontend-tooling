import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

/// The in-memory [GitHubRepositoryInterface] of the tests: PRs keyed by head
/// branch, every write logged in [events].
class FakeGitHub extends Fake implements GitHubRepositoryInterface {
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

  /// Method name → how many of its next calls answer [failure] as a `Left`, as
  /// `gh` does once its own retries are spent (an [InfraFailure]) or at once (a
  /// plain [GateError]).
  final failures = <String, int>{};
  Object failure = GateError('network down', transient: true);

  /// The methods called under [InfraRetry.display], in order.
  final displayed = <String>[];

  /// The scripted failure for [method], when one is due.
  Failure? _call(String method) {
    calls.add(method);
    if (InfraRetry.inDisplay) displayed.add(method);
    final left = failures[method] ?? 0;
    if (left <= 0) return null;
    failures[method] = left - 1;
    return fromThrown(failure);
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
  Future<Either<Failure, PullRequest?>> findPr({
    required String head,
    String? base,
  }) async {
    final fail = _call('findPr');
    if (fail != null) return left(fail);
    final pr = prs[head];
    return right(pr != null && (base == null || pr.base == base) ? pr : null);
  }

  @override
  Future<Either<Failure, Map<String, PullRequest>>> findPrs({
    required String headPrefix,
  }) async {
    final fail = _call('findPrs');
    if (fail != null) return left(fail);
    return right({
      for (final e in prs.entries)
        if (e.key.startsWith(headPrefix)) e.key: e.value,
    });
  }

  @override
  Future<Either<Failure, PullRequest>> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) async {
    final fail = _call('createPr');
    if (fail != null) return left(fail);
    events.add('createPr $head');
    posted.addAll([title, body]);
    return right(
      prs[head] = PullRequest(
        prs.length + 1,
        'https://pr/$head',
        'OPEN',
        isDraft: true,
        base: base,
        body: body,
      ),
    );
  }

  @override
  Future<Either<Failure, Unit>> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  }) async {
    final fail = _call('editPr');
    if (fail != null) return left(fail);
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
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> markReady(int number) async {
    final fail = _call('markReady');
    if (fail != null) return left(fail);
    events.add('ready $number');
    _updatePr(number, (pr) => _copy(pr, isDraft: false));
    return right(unit);
  }

  @override
  Future<Either<Failure, String>> defaultBranch() async {
    calls.add('defaultBranch');
    return right(defaultBranchName);
  }

  @override
  Future<Either<Failure, Unit>> commentPr(int number, String body) async {
    final fail = _call('commentPr');
    if (fail != null) return left(fail);
    events.add('comment ${body.split('\n').first}');
    posted.add(body);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> commentIssue(int number, String body) async {
    final fail = _call('commentIssue');
    if (fail != null) return left(fail);
    events.add('commentIssue $number');
    posted.add(body);
    issueComments.putIfAbsent(number, () => []).add(body);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async {
    final fail = _call('review');
    if (fail != null) return left(fail);
    events.add('review ${comments.length}');
    posted.addAll([body, for (final c in comments) c.body]);
    for (final c in comments) {
      if (dropInlineComments > 0) {
        dropInlineComments--;
      } else {
        inlineComments.add(c.body);
      }
    }
    return right(unit);
  }

  /// Finding id → the replies [replyToFinding] posted under its comment.
  final replies = <(String, String)>[];

  @override
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  ) async {
    final fail = _call('replyToFinding');
    if (fail != null) return left(fail);
    events.add('reply $id');
    posted.add(body);
    replies.add((id, body));
    return right(unit);
  }

  /// What [reviewComments] answers; by default the bodies [review] posted
  /// inline, in order.
  final inlineComments = <String>[];

  /// How many of the next inline comments GitHub accepts but never shows.
  int dropInlineComments = 0;

  @override
  Future<Either<Failure, List<String>>> reviewComments(int number) async {
    final fail = _call('reviewComments');
    if (fail != null) return left(fail);
    return right([...inlineComments]);
  }

  @override
  Future<Either<Failure, Issue?>> findIssue(String titlePrefix) async {
    calls.add('findIssue');
    final named = issuesByTitle[titlePrefix];
    if (named != null) return right(named);
    for (final i in issues.values) {
      if (i.title.startsWith(titlePrefix)) return right(i);
    }
    return right(null);
  }

  @override
  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  }) async {
    final fail = _call('createIssue');
    if (fail != null) return left(fail);
    events.add('issue $title');
    posted.addAll([title, body]);
    final number = issues.keys.fold(98, (a, b) => a > b ? a : b) + 1;
    return right(
      issues[number] = Issue(
        number,
        'https://issue/$number',
        'OPEN',
        title: title,
        body: body,
      ),
    );
  }

  @override
  Future<Either<Failure, Issue>> issue(int number) async {
    final fail = _call('issue');
    if (fail != null) return left(fail);
    return right(issues[number] ?? Issue(number, '', 'OPEN'));
  }

  @override
  Future<Either<Failure, Unit>> editIssue(
    int number, {
    required String body,
  }) async {
    final fail = _call('editIssue');
    if (fail != null) return left(fail);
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
    return right(unit);
  }

  @override
  Future<Either<Failure, Milestone?>> findMilestone(String title) async {
    for (final m in milestones.values) {
      if (m.title == title) return right(m);
    }
    return right(null);
  }

  @override
  Future<Either<Failure, Milestone>> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) async {
    events.add('createMilestone $title');
    final number = milestones.length + 1;
    return right(
      milestones[number] = Milestone(
        number,
        title,
        description: description,
        dueOn: dueOn,
      ),
    );
  }

  @override
  Future<Either<Failure, Unit>> updateMilestone(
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
    return right(unit);
  }

  @override
  Future<Either<Failure, List<Issue>>> milestoneIssues(String title) async =>
      right([
        for (final i in issues.values)
          if (i.milestone == title) i,
      ]);

  @override
  Future<Either<Failure, Unit>> closeMilestone(int number) async {
    events.add('closeMilestone $number');
    final m = milestones[number]!;
    milestones[number] = Milestone(
      number,
      m.title,
      description: m.description,
      dueOn: m.dueOn,
      open: false,
    );
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> setMilestone(
    int issueOrPr,
    int milestone,
  ) async {
    events.add('setMilestone $issueOrPr $milestone');
    final i = issues[issueOrPr];
    final m = milestones[milestone];
    if (i == null || m == null) return right(unit);
    issues[issueOrPr] = Issue(
      i.number,
      i.url,
      i.state,
      title: i.title,
      body: i.body,
      milestone: m.title,
      milestoneNumber: m.number,
    );
    return right(unit);
  }

  @override
  Future<Either<Failure, List<Issue>>> blockedBy(int issue) async => right([
    for (final n in blockedByLinks[issue] ?? const <int>{})
      issues[n] ?? Issue(n, '', 'OPEN'),
  ]);

  @override
  Future<Either<Failure, Unit>> addBlockedBy(int issue, int blocker) async {
    events.add('addBlockedBy $issue $blocker');
    blockedByLinks.putIfAbsent(issue, () => {}).add(blocker);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> addSubIssue(int parent, int child) async {
    subIssues.putIfAbsent(parent, () => {}).add(child);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> closeIssue(
    int number, {
    String? comment,
  }) async {
    events.add('close $number');
    final i = issues[number];
    if (i == null) return right(unit);
    issues[number] = Issue(
      i.number,
      i.url,
      'CLOSED',
      title: i.title,
      body: i.body,
      milestone: i.milestone,
      milestoneNumber: i.milestoneNumber,
    );
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> ensureLabel(
    String name,
    String color,
    String description,
  ) async => right(unit);
}
