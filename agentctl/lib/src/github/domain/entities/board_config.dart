import 'package:freezed_annotation/freezed_annotation.dart';

part 'board_config.freezed.dart';

enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }

const Map<String, BoardStatus> boardStatusKeys = <String, BoardStatus>{
  'backlog': BoardStatus.backlog,
  'draft': BoardStatus.draft,
  'ready': BoardStatus.ready,
  'in_progress': BoardStatus.inProgress,
  'in_review': BoardStatus.inReview,
  'done': BoardStatus.done,
};

const List<String> boardFieldKeys = <String>[
  'status',
  'priority',
  'size',
  'estimate',
  'start',
  'target',
];

@freezed
abstract class BoardConfig with _$BoardConfig {
  const factory BoardConfig({
    required String owner,
    required int number,

    required Map<String, String> fields,

    required Map<BoardStatus, String> statuses,
  }) = _BoardConfig;
}
