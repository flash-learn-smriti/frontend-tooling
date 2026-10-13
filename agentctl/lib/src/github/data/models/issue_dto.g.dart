// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'issue_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_IssueDto _$IssueDtoFromJson(Map<String, dynamic> json) => _IssueDto(
  number: (json['number'] as num).toInt(),
  state: json['state'] as String,
  url: json['url'] as String? ?? '',
  htmlUrl: json['html_url'] as String?,
  title: json['title'] as String? ?? '',
  body: json['body'] as String? ?? '',
  milestone: json['milestone'] as Map<String, dynamic>?,
);

Map<String, dynamic> _$IssueDtoToJson(_IssueDto instance) => <String, dynamic>{
  'number': instance.number,
  'state': instance.state,
  'url': instance.url,
  'html_url': instance.htmlUrl,
  'title': instance.title,
  'body': instance.body,
  'milestone': instance.milestone,
};
