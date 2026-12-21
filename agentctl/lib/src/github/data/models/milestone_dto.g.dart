// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'milestone_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MilestoneDto _$MilestoneDtoFromJson(Map<String, dynamic> json) =>
    _MilestoneDto(
      number: (json['number'] as num).toInt(),
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      state: json['state'] as String? ?? 'open',
      dueOn: json['due_on'] as String?,
    );

Map<String, dynamic> _$MilestoneDtoToJson(_MilestoneDto instance) =>
    <String, dynamic>{
      'number': instance.number,
      'title': instance.title,
      'description': instance.description,
      'state': instance.state,
      'due_on': instance.dueOn,
    };
