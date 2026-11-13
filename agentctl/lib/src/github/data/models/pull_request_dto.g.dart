// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pull_request_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PullRequestDto _$PullRequestDtoFromJson(Map<String, dynamic> json) =>
    _PullRequestDto(
      number: (json['number'] as num).toInt(),
      url: json['url'] as String,
      state: json['state'] as String,
      isDraft: json['isDraft'] as bool? ?? false,
      baseRefName: json['baseRefName'] as String? ?? '',
      headRefName: json['headRefName'] as String? ?? '',
      headRefOid: json['headRefOid'] as String? ?? '',
      body: json['body'] as String? ?? '',
      closingIssuesReferences:
          (json['closingIssuesReferences'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          const <Map<String, Object?>>[],
    );

Map<String, dynamic> _$PullRequestDtoToJson(_PullRequestDto instance) =>
    <String, dynamic>{
      'number': instance.number,
      'url': instance.url,
      'state': instance.state,
      'isDraft': instance.isDraft,
      'baseRefName': instance.baseRefName,
      'headRefName': instance.headRefName,
      'headRefOid': instance.headRefOid,
      'body': instance.body,
      'closingIssuesReferences': instance.closingIssuesReferences,
    };
