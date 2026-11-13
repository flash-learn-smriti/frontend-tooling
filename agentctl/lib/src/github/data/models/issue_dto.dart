import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'issue_dto.freezed.dart';
part 'issue_dto.g.dart';

@freezed
abstract class IssueDto with _$IssueDto {
  const IssueDto._();

  const factory IssueDto({
    required int number,
    required String state,
    @Default('') String url,
    @JsonKey(name: 'html_url') String? htmlUrl,
    @Default('') String title,
    @Default('') String body,
    Map<String, Object?>? milestone,
  }) = _IssueDto;

  factory IssueDto.fromJson(Map<String, Object?> json) =>
      _$IssueDtoFromJson(json);

  Issue toEntity() => Issue(
    number,
    url.isNotEmpty ? url : htmlUrl ?? '',
    state.toUpperCase(),
    title: title,
    body: body,
    milestone: milestone == null ? null : '${milestone!['title']}',
    milestoneNumber: (milestone?['number'] as num?)?.toInt(),
  );
}
