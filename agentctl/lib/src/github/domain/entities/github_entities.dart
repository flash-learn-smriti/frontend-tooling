import 'package:freezed_annotation/freezed_annotation.dart';

part 'github_entities.freezed.dart';

@freezed
abstract class PullRequest with _$PullRequest {
  const factory PullRequest(
    int number,
    String url,

    String state, {
    @Default(false) bool isDraft,

    @Default('') String base,

    @Default('') String head,

    @Default('') String headOid,
    @Default('') String body,

    @Default(<int>[]) List<int> linkedIssues,
  }) = _PullRequest;
  const PullRequest._();

  bool get merged => state == 'MERGED';
  bool get ready => state == 'OPEN' && !isDraft;
}

@freezed
abstract class Issue with _$Issue {
  const factory Issue(
    int number,
    String url,

    String state, {
    @Default('') String title,
    @Default('') String body,

    String? milestone,
    int? milestoneNumber,
  }) = _Issue;
  const Issue._();

  bool get open => state == 'OPEN';
}

@freezed
abstract class Milestone with _$Milestone {
  const factory Milestone(
    int number,
    String title, {
    @Default('') String description,

    DateTime? dueOn,
    @Default(true) bool open,
  }) = _Milestone;
}

@freezed
abstract class ReviewComment with _$ReviewComment {
  const factory ReviewComment(String path, int line, String body) =
      _ReviewComment;
}
