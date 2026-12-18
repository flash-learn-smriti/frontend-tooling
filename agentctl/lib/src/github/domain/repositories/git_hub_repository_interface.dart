import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:fpdart/fpdart.dart';

abstract interface class GitHubRepositoryInterface {
  Future<Either<Failure, PullRequest?>> findPr({
    required String head,
    String? base,
  });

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
    List<String> addLabels = const <String>[],
    List<String> removeLabels = const <String>[],
    String? base,
  });
  Future<Either<Failure, Unit>> markReady(int number);

  Future<Either<Failure, String>> defaultBranch();
  Future<Either<Failure, Unit>> commentPr(int number, String body);
  Future<Either<Failure, Unit>> commentIssue(int number, String body);

  Future<Either<Failure, Unit>> review(
    int number,
    String body,
    List<ReviewComment> comments,
  );

  Future<Either<Failure, List<String>>> reviewComments(int number);

  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  );

  Future<Either<Failure, Issue?>> findIssue(String titlePrefix);
  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const <String>[],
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
