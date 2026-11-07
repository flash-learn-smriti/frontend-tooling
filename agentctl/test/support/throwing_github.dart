import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';

/// A [GitHubRepositoryInterface] that unwraps each `Either` with `orThrow()`,
/// so tests can call it with plain returns and thrown errors.
class ThrowingGitHub {
  ThrowingGitHub(this._gh);

  final GitHubRepositoryInterface _gh;

  Future<PullRequest?> findPr({required String head, String? base}) =>
      _gh.findPr(head: head, base: base).orThrow();

  Future<Map<String, PullRequest>> findPrs({required String headPrefix}) =>
      _gh.findPrs(headPrefix: headPrefix).orThrow();

  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) => _gh
      .createPr(head: head, base: base, title: title, body: body, draft: draft)
      .orThrow();

  Future<void> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  }) => _gh
      .editPr(
        number,
        body: body,
        addLabels: addLabels,
        removeLabels: removeLabels,
        base: base,
      )
      .orThrow();

  Future<void> markReady(int number) => _gh.markReady(number).orThrow();

  Future<String> defaultBranch() => _gh.defaultBranch().orThrow();

  Future<void> commentPr(int number, String body) =>
      _gh.commentPr(number, body).orThrow();

  Future<void> commentIssue(int number, String body) =>
      _gh.commentIssue(number, body).orThrow();

  Future<void> review(int number, String body, List<ReviewComment> comments) =>
      _gh.review(number, body, comments).orThrow();

  Future<List<String>> reviewComments(int number) =>
      _gh.reviewComments(number).orThrow();

  Future<void> replyToFinding(int number, String id, String body) =>
      _gh.replyToFinding(number, id, body).orThrow();

  Future<Issue?> findIssue(String titlePrefix) =>
      _gh.findIssue(titlePrefix).orThrow();

  Future<Issue> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  }) => _gh
      .createIssue(title: title, body: body, labels: labels, assignMe: assignMe)
      .orThrow();

  Future<Issue> issue(int number) => _gh.issue(number).orThrow();

  Future<void> editIssue(int number, {required String body}) =>
      _gh.editIssue(number, body: body).orThrow();

  Future<Milestone?> findMilestone(String title) =>
      _gh.findMilestone(title).orThrow();

  Future<Milestone> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) => _gh
      .createMilestone(title, description: description, dueOn: dueOn)
      .orThrow();

  Future<void> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  }) => _gh
      .updateMilestone(number, description: description, dueOn: dueOn)
      .orThrow();

  Future<List<Issue>> milestoneIssues(String title) =>
      _gh.milestoneIssues(title).orThrow();

  Future<void> closeMilestone(int number) =>
      _gh.closeMilestone(number).orThrow();

  Future<void> setMilestone(int issueOrPr, int milestone) =>
      _gh.setMilestone(issueOrPr, milestone).orThrow();

  Future<List<Issue>> blockedBy(int issue) => _gh.blockedBy(issue).orThrow();

  Future<void> addBlockedBy(int issue, int blocker) =>
      _gh.addBlockedBy(issue, blocker).orThrow();

  Future<void> addSubIssue(int parent, int child) =>
      _gh.addSubIssue(parent, child).orThrow();

  Future<void> closeIssue(int number, {String? comment}) =>
      _gh.closeIssue(number, comment: comment).orThrow();

  Future<void> ensureLabel(String name, String color, String description) =>
      _gh.ensureLabel(name, color, description).orThrow();
}
