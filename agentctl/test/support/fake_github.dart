import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class FakeGitHub extends Fake implements GitHubRepositoryInterface {
  final Map<String, PullRequest> prs = <String, PullRequest>{};
  final List<String> events = <String>[];

  final List<String> calls = <String>[];

  final List<String> posted = <String>[];

  final Map<int, List<String>> issueComments = <int, List<String>>{};

  final Map<int, Issue> issues = <int, Issue>{};
  final Map<int, Milestone> milestones = <int, Milestone>{};

  final Map<int, Set<int>> blockedByLinks = <int, Set<int>>{};

  final Map<String, Issue> issuesByTitle = <String, Issue>{};

  String defaultBranchName = 'main';

  final Map<String, int> failures = <String, int>{};
  Object failure = GateError('network down', transient: true);

  final List<String> displayed = <String>[];

  Failure? _call(String method) {
    calls.add(method);
    if (InfraRetry.inDisplay) {
      displayed.add(method);
    }
    final int left = failures[method] ?? 0;
    if (left <= 0) {
      return null;
    }
    failures[method] = left - 1;
    return fromThrown(failure);
  }

  void Function(int pr, int issue)? onLink;

  final Map<int, Set<int>> subIssues = <int, Set<int>>{};

  void _updatePr(int number, PullRequest Function(PullRequest pr) update) {
    for (final MapEntry<String, PullRequest> e in prs.entries.toList()) {
      if (e.value.number == number) {
        prs[e.key] = update(e.value);
      }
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
    final Failure? fail = _call('findPr');
    if (fail != null) {
      return left(fail);
    }
    final PullRequest? pr = prs[head];
    return right(pr != null && (base == null || pr.base == base) ? pr : null);
  }

  @override
  Future<Either<Failure, Map<String, PullRequest>>> findPrs({
    required String headPrefix,
  }) async {
    final Failure? fail = _call('findPrs');
    if (fail != null) {
      return left(fail);
    }
    return right(<String, PullRequest>{
      for (final MapEntry<String, PullRequest> e in prs.entries)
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
    final Failure? fail = _call('createPr');
    if (fail != null) {
      return left(fail);
    }
    events.add('createPr $head');
    posted.addAll(<String>[title, body]);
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
    List<String> addLabels = const <String>[],
    List<String> removeLabels = const <String>[],
    String? base,
  }) async {
    final Failure? fail = _call('editPr');
    if (fail != null) {
      return left(fail);
    }
    if (addLabels.isNotEmpty) {
      events.add('labels $addLabels');
    }
    if (body != null) {
      posted.add(body);
      _updatePr(number, (PullRequest pr) => _copy(pr, body: body));
    }
    if (base != null) {
      _updatePr(number, (PullRequest pr) {
        final List<int> linked = <int>{
          ...pr.linkedIssues,
          if (base == defaultBranchName)
            for (final RegExpMatch m in RegExp(
              r'Closes #(\d+)',
            ).allMatches(pr.body))
              int.parse(m[1]!),
        }.toList();
        for (final int issue in linked) {
          if (!pr.linkedIssues.contains(issue)) {
            onLink?.call(pr.number, issue);
          }
        }
        return _copy(pr, base: base, linkedIssues: linked);
      });
      events.add('retarget $number $base');
    }
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> markReady(int number) async {
    final Failure? fail = _call('markReady');
    if (fail != null) {
      return left(fail);
    }
    events.add('ready $number');
    _updatePr(number, (PullRequest pr) => _copy(pr, isDraft: false));
    return right(unit);
  }

  @override
  Future<Either<Failure, String>> defaultBranch() async {
    calls.add('defaultBranch');
    return right(defaultBranchName);
  }

  @override
  Future<Either<Failure, Unit>> commentPr(int number, String body) async {
    final Failure? fail = _call('commentPr');
    if (fail != null) {
      return left(fail);
    }
    events.add('comment ${body.split('\n').first}');
    posted.add(body);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> commentIssue(int number, String body) async {
    final Failure? fail = _call('commentIssue');
    if (fail != null) {
      return left(fail);
    }
    events.add('commentIssue $number');
    posted.add(body);
    issueComments.putIfAbsent(number, () => <String>[]).add(body);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async {
    final Failure? fail = _call('review');
    if (fail != null) {
      return left(fail);
    }
    events.add('review ${comments.length}');
    posted.addAll(<String>[
      body,
      for (final ReviewComment c in comments) c.body,
    ]);
    for (final ReviewComment c in comments) {
      if (dropInlineComments > 0) {
        dropInlineComments--;
      } else {
        inlineComments.add(c.body);
      }
    }
    return right(unit);
  }

  final List<(String, String)> replies = <(String, String)>[];

  @override
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  ) async {
    final Failure? fail = _call('replyToFinding');
    if (fail != null) {
      return left(fail);
    }
    events.add('reply $id');
    posted.add(body);
    replies.add((id, body));
    return right(unit);
  }

  final List<String> inlineComments = <String>[];

  int dropInlineComments = 0;

  @override
  Future<Either<Failure, List<String>>> reviewComments(int number) async {
    final Failure? fail = _call('reviewComments');
    if (fail != null) {
      return left(fail);
    }
    return right(<String>[...inlineComments]);
  }

  @override
  Future<Either<Failure, Issue?>> findIssue(String titlePrefix) async {
    calls.add('findIssue');
    final Issue? named = issuesByTitle[titlePrefix];
    if (named != null) {
      return right(named);
    }
    for (final Issue i in issues.values) {
      if (i.title.startsWith(titlePrefix)) {
        return right(i);
      }
    }
    return right(null);
  }

  @override
  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const <String>[],
    bool assignMe = false,
  }) async {
    final Failure? fail = _call('createIssue');
    if (fail != null) {
      return left(fail);
    }
    events.add('issue $title');
    posted.addAll(<String>[title, body]);
    final int number =
        issues.keys.fold(98, (int a, int b) => a > b ? a : b) + 1;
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
    final Failure? fail = _call('issue');
    if (fail != null) {
      return left(fail);
    }
    return right(issues[number] ?? Issue(number, '', 'OPEN'));
  }

  @override
  Future<Either<Failure, Unit>> editIssue(
    int number, {
    required String body,
  }) async {
    final Failure? fail = _call('editIssue');
    if (fail != null) {
      return left(fail);
    }
    events.add('editIssue $number');
    posted.add(body);
    final Issue i = issues[number] ?? Issue(number, '', 'OPEN');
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
    for (final Milestone m in milestones.values) {
      if (m.title == title) {
        return right(m);
      }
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
    final int number = milestones.length + 1;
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
    final Milestone m = milestones[number]!;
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
      right(<Issue>[
        for (final Issue i in issues.values)
          if (i.milestone == title) i,
      ]);

  @override
  Future<Either<Failure, Unit>> closeMilestone(int number) async {
    events.add('closeMilestone $number');
    final Milestone m = milestones[number]!;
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
    final Issue? i = issues[issueOrPr];
    final Milestone? m = milestones[milestone];
    if (i == null || m == null) {
      return right(unit);
    }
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
  Future<Either<Failure, List<Issue>>> blockedBy(int issue) async =>
      right(<Issue>[
        for (final int n in blockedByLinks[issue] ?? const <int>{})
          issues[n] ?? Issue(n, '', 'OPEN'),
      ]);

  @override
  Future<Either<Failure, Unit>> addBlockedBy(int issue, int blocker) async {
    events.add('addBlockedBy $issue $blocker');
    blockedByLinks.putIfAbsent(issue, () => <int>{}).add(blocker);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> addSubIssue(int parent, int child) async {
    subIssues.putIfAbsent(parent, () => <int>{}).add(child);
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> closeIssue(
    int number, {
    String? comment,
  }) async {
    events.add('close $number');
    final Issue? i = issues[number];
    if (i == null) {
      return right(unit);
    }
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
