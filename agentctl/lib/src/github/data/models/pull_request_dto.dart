import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_dto.freezed.dart';
part 'pull_request_dto.g.dart';

@freezed
abstract class PullRequestDto with _$PullRequestDto {
  const factory PullRequestDto({
    required int number,
    required String url,
    required String state,
    @Default(false) bool isDraft,
    @Default('') String baseRefName,
    @Default('') String headRefName,
    @Default('') String headRefOid,
    @Default('') String body,
    @Default(<Map<String, Object?>>[])
    List<Map<String, Object?>> closingIssuesReferences,
  }) = _PullRequestDto;
  const PullRequestDto._();

  factory PullRequestDto.fromJson(Map<String, Object?> json) =>
      _$PullRequestDtoFromJson(json);

  PullRequest toEntity() => PullRequest(
    number,
    url,
    state,
    isDraft: isDraft,
    base: baseRefName,
    head: headRefName,
    headOid: headRefOid,
    body: body,
    linkedIssues: <int>[
      for (final Map<String, Object?> i in closingIssuesReferences)
        (i['number']! as num).toInt(),
    ],
  );
}
