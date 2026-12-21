import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'milestone_dto.freezed.dart';
part 'milestone_dto.g.dart';

@freezed
abstract class MilestoneDto with _$MilestoneDto {
  const factory MilestoneDto({
    required int number,
    required String title,
    @Default('') String description,
    @Default('open') String state,
    @JsonKey(name: 'due_on') String? dueOn,
  }) = _MilestoneDto;
  const MilestoneDto._();

  factory MilestoneDto.fromJson(Map<String, Object?> json) =>
      _$MilestoneDtoFromJson(json);

  Milestone toEntity() => Milestone(
    number,
    title,
    description: description,
    dueOn: dueOn == null ? null : DateTime.parse(dueOn!),
    open: state != 'closed',
  );
}
