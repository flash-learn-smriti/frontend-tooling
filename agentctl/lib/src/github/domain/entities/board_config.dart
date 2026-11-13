import 'package:freezed_annotation/freezed_annotation.dart';

part 'board_config.freezed.dart';

enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }

/// yaml key → status: backlog, draft, ready, in_progress, in_review, done.
const Map<String, BoardStatus> boardStatusKeys = {
  'backlog': BoardStatus.backlog,
  'draft': BoardStatus.draft,
  'ready': BoardStatus.ready,
  'in_progress': BoardStatus.inProgress,
  'in_review': BoardStatus.inReview,
  'done': BoardStatus.done,
};

/// status, priority, size, estimate, start, target.
const List<String> boardFieldKeys = [
  'status',
  'priority',
  'size',
  'estimate',
  'start',
  'target',
];

/// The Smriti GitHub Projects board: where it is and what its fields and
/// Status options are called.
@freezed
abstract class BoardConfig with _$BoardConfig {
  const factory BoardConfig({
    required String owner,
    required int number,

    /// `status`, `priority`, `size`, `estimate`, `start`, `target` → field name.
    required Map<String, String> fields,

    /// Status → its option name on the board.
    required Map<BoardStatus, String> statuses,
  }) = _BoardConfig;
}
