part of 'secrets.dart';

class RedactingGitHub implements GitHubRepositoryInterface {
  RedactingGitHub(this._inner, this._secrets, this._ledger);

  final GitHubRepositoryInterface _inner;
  final Ledger _ledger;
  SecretSet _secrets;

  Future<Either<Failure, T>> _send<T>(
    String where,
    Future<Either<Failure, T>> Function(String Function(String text) clean)
    send,
  ) async {
    _secrets = _secrets.refreshed();
    final Set<String> names = <String>{};
    String clean(String text) {
      names.addAll(_secrets.find(text));
      return _secrets.redact(text);
    }

    try {
      return await send(clean);
    } finally {
      if (names.isNotEmpty) {
        _ledger.record(LedgerRow.redacted(where: where, names: names.toList()));
      }
    }
  }

  @override
  Future<Either<Failure, PullRequest>> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) => _send(
    'createPr',
    (String Function(String text) c) => _inner.createPr(
      head: head,
      base: base,
      title: c(title),
      body: c(body),
      draft: draft,
    ),
  );

  @override
  Future<Either<Failure, Unit>> editPr(
    int number, {
    String? body,
    List<String> addLabels = const <String>[],
    List<String> removeLabels = const <String>[],
    String? base,
  }) => _send(
    'editPr',
    (String Function(String text) c) => _inner.editPr(
      number,
      body: body == null ? null : c(body),
      addLabels: addLabels,
      removeLabels: removeLabels,
      base: base,
    ),
  );

  @override
  Future<Either<Failure, Unit>> commentPr(int number, String body) => _send(
    'commentPr',
    (String Function(String text) c) => _inner.commentPr(number, c(body)),
  );

  @override
  Future<Either<Failure, Unit>> commentIssue(int number, String body) => _send(
    'commentIssue',
    (String Function(String text) c) => _inner.commentIssue(number, c(body)),
  );

  @override
  Future<Either<Failure, Unit>> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) => _send(
    'review',
    (String Function(String text) c) =>
        _inner.review(number, c(body), <ReviewComment>[
          for (final ReviewComment r in comments)
            ReviewComment(r.path, r.line, c(r.body)),
        ]),
  );

  @override
  Future<Either<Failure, List<String>>> reviewComments(int number) =>
      _inner.reviewComments(number);

  @override
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  ) => _send(
    'replyToFinding',
    (String Function(String text) c) =>
        _inner.replyToFinding(number, id, c(body)),
  );

  @override
  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const <String>[],
    bool assignMe = false,
  }) => _send(
    'createIssue',
    (String Function(String text) c) => _inner.createIssue(
      title: c(title),
      body: c(body),
      labels: labels,
      assignMe: assignMe,
    ),
  );

  @override
  Future<Either<Failure, Unit>> editIssue(int number, {required String body}) =>
      _send(
        'editIssue',
        (String Function(String text) c) =>
            _inner.editIssue(number, body: c(body)),
      );

  @override
  Future<Either<Failure, Unit>> closeIssue(int number, {String? comment}) =>
      _send(
        'closeIssue',
        (String Function(String text) c) => _inner.closeIssue(
          number,
          comment: comment == null ? null : c(comment),
        ),
      );

  @override
  Future<Either<Failure, Milestone>> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) => _send(
    'createMilestone',
    (String Function(String text) c) => _inner.createMilestone(
      c(title),
      description: c(description),
      dueOn: dueOn,
    ),
  );

  @override
  Future<Either<Failure, Unit>> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  }) => _send(
    'updateMilestone',
    (String Function(String text) c) => _inner.updateMilestone(
      number,
      description: description == null ? null : c(description),
      dueOn: dueOn,
    ),
  );

  @override
  Future<Either<Failure, PullRequest?>> findPr({
    required String head,
    String? base,
  }) => _inner.findPr(head: head, base: base);

  @override
  Future<Either<Failure, Map<String, PullRequest>>> findPrs({
    required String headPrefix,
  }) => _inner.findPrs(headPrefix: headPrefix);

  @override
  Future<Either<Failure, Unit>> markReady(int number) =>
      _inner.markReady(number);

  @override
  Future<Either<Failure, String>> defaultBranch() => _inner.defaultBranch();

  @override
  Future<Either<Failure, Issue?>> findIssue(String titlePrefix) =>
      _inner.findIssue(titlePrefix);

  @override
  Future<Either<Failure, Issue>> issue(int number) => _inner.issue(number);

  @override
  Future<Either<Failure, Milestone?>> findMilestone(String title) =>
      _inner.findMilestone(title);

  @override
  Future<Either<Failure, List<Issue>>> milestoneIssues(String title) =>
      _inner.milestoneIssues(title);

  @override
  Future<Either<Failure, Unit>> closeMilestone(int number) =>
      _inner.closeMilestone(number);

  @override
  Future<Either<Failure, Unit>> setMilestone(int issueOrPr, int milestone) =>
      _inner.setMilestone(issueOrPr, milestone);

  @override
  Future<Either<Failure, List<Issue>>> blockedBy(int issue) =>
      _inner.blockedBy(issue);

  @override
  Future<Either<Failure, Unit>> addBlockedBy(int issue, int blocker) =>
      _inner.addBlockedBy(issue, blocker);

  @override
  Future<Either<Failure, Unit>> addSubIssue(int parent, int child) =>
      _inner.addSubIssue(parent, child);

  @override
  Future<Either<Failure, Unit>> ensureLabel(
    String name,
    String color,
    String description,
  ) => _inner.ensureLabel(name, color, description);
}
