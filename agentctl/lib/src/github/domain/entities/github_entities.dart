import 'package:freezed_annotation/freezed_annotation.dart';

part 'github_entities.freezed.dart';

@freezed
abstract class PullRequest with _$PullRequest {
  const PullRequest._();

  const factory PullRequest(
    int number,
    String url,

    /// `OPEN`, `CLOSED` or `MERGED`.
    String state, {
    @Default(false) bool isDraft,

    /// `baseRefName`: the branch the PR targets.
    @Default('') String base,

    /// `headRefName`: the PR's branch; empty when the query did not ask.
    @Default('') String head,

    /// `headRefOid`: the commit the PR's branch points at.
    @Default('') String headOid,
    @Default('') String body,

    /// The issues in the PR's Development panel (`closingIssuesReferences`).
    @Default(<int>[]) List<int> linkedIssues,
  }) = _PullRequest;

  bool get merged => state == 'MERGED';
  bool get ready => state == 'OPEN' && !isDraft;
}

@freezed
abstract class Issue with _$Issue {
  const Issue._();

  const factory Issue(
    int number,
    String url,

    /// `OPEN` or `CLOSED`.
    String state, {
    @Default('') String title,
    @Default('') String body,

    /// The milestone's title, null when the issue has none.
    String? milestone,
    int? milestoneNumber,
  }) = _Issue;

  bool get open => state == 'OPEN';
}

@freezed
abstract class Milestone with _$Milestone {
  const factory Milestone(
    int number,
    String title, {
    @Default('') String description,

    /// Midnight UTC of the due date; compare by date only.
    DateTime? dueOn,
    @Default(true) bool open,
  }) = _Milestone;
}

/// An inline review comment on the new side of a PR's diff.
@freezed
abstract class ReviewComment with _$ReviewComment {
  const factory ReviewComment(String path, int line, String body) =
      _ReviewComment;
}
