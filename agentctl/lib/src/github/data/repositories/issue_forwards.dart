import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/data/repositories/github_issues.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:fpdart/fpdart.dart';

mixin IssueForwards implements GitHubRepositoryInterface {
  GitHubIssues get issues;

  @override
  Future<Either<Failure, Issue?>> findIssue(String titlePrefix) =>
      issues.findIssue(titlePrefix);

  @override
  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const <String>[],
    bool assignMe = false,
  }) => issues.createIssue(
    title: title,
    body: body,
    labels: labels,
    assignMe: assignMe,
  );

  @override
  Future<Either<Failure, Issue>> issue(int number) => issues.issue(number);

  @override
  Future<Either<Failure, Unit>> editIssue(int number, {required String body}) =>
      issues.editIssue(number, body: body);

  @override
  Future<Either<Failure, Milestone?>> findMilestone(String title) =>
      issues.findMilestone(title);

  @override
  Future<Either<Failure, Milestone>> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) => issues.createMilestone(title, description: description, dueOn: dueOn);

  @override
  Future<Either<Failure, Unit>> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  }) => issues.updateMilestone(number, description: description, dueOn: dueOn);

  @override
  Future<Either<Failure, List<Issue>>> milestoneIssues(String title) =>
      issues.milestoneIssues(title);

  @override
  Future<Either<Failure, Unit>> closeMilestone(int number) =>
      issues.closeMilestone(number);

  @override
  Future<Either<Failure, Unit>> setMilestone(int issueOrPr, int milestone) =>
      issues.setMilestone(issueOrPr, milestone);

  @override
  Future<Either<Failure, List<Issue>>> blockedBy(int issue) =>
      issues.blockedBy(issue);

  @override
  Future<Either<Failure, Unit>> addBlockedBy(int issue, int blocker) =>
      issues.addBlockedBy(issue, blocker);

  @override
  Future<Either<Failure, Unit>> addSubIssue(int parent, int child) =>
      issues.addSubIssue(parent, child);

  @override
  Future<Either<Failure, Unit>> closeIssue(int number, {String? comment}) =>
      issues.closeIssue(number, comment: comment);

  @override
  Future<Either<Failure, Unit>> ensureLabel(
    String name,
    String color,
    String description,
  ) => issues.ensureLabel(name, color, description);
}
