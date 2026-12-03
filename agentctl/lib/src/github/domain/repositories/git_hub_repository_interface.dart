import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:fpdart/fpdart.dart';

/// Everything the workflow does on GitHub. Only the orchestrator talks to
/// GitHub; agents have no `gh` and no network route to it.
abstract interface class GitHubRepositoryInterface {
  Future<Either<Failure, PullRequest?>> findPr({
    required String head,
    String? base,
  });

  /// Every PR whose head branch starts with [headPrefix] (search, plus the
  /// open list the search index may lag behind), keyed by head branch; an
  /// open or merged PR wins over a closed one of the same branch.
  Future<Either<Failure, Map<String, PullRequest>>> findPrs({
    required String headPrefix,
  });
  Future<Either<Failure, PullRequest>> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  });
  Future<Either<Failure, Unit>> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  });
  Future<Either<Failure, Unit>> markReady(int number);

  /// The branch keywords like `Closes #N` link a PR from.
  Future<Either<Failure, String>> defaultBranch();
  Future<Either<Failure, Unit>> commentPr(int number, String body);
  Future<Either<Failure, Unit>> commentIssue(int number, String body);

  /// A `COMMENT` review; comments GitHub rejects (a line outside the diff)
  /// are folded into the review body instead.
  Future<Either<Failure, Unit>> review(
    int number,
    String body,
    List<ReviewComment> comments,
  );

  /// The bodies of the inline comments on PR [number]'s diff.
  Future<Either<Failure, List<String>>> reviewComments(int number);

  /// A reply under the inline comment of review finding [id] on PR [number]
  /// (the one whose body starts `**<id> ·`); a PR comment when none shows.
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  );

  Future<Either<Failure, Issue?>> findIssue(String titlePrefix);
  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  });
  Future<Either<Failure, Issue>> issue(int number);
  Future<Either<Failure, Unit>> editIssue(int number, {required String body});
  Future<Either<Failure, Milestone?>> findMilestone(String title);
  Future<Either<Failure, Milestone>> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  });
  Future<Either<Failure, Unit>> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  });
  Future<Either<Failure, List<Issue>>> milestoneIssues(String title);
  Future<Either<Failure, Unit>> closeMilestone(int number);

  /// Works for a PR too; [milestone] is the milestone's number.
  Future<Either<Failure, Unit>> setMilestone(int issueOrPr, int milestone);
  Future<Either<Failure, List<Issue>>> blockedBy(int issue);
  Future<Either<Failure, Unit>> addBlockedBy(int issue, int blocker);
  Future<Either<Failure, Unit>> addSubIssue(int parent, int child);
  Future<Either<Failure, Unit>> closeIssue(int number, {String? comment});
  Future<Either<Failure, Unit>> ensureLabel(
    String name,
    String color,
    String description,
  );
}
