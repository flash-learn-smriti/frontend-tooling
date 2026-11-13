import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'review_state.freezed.dart';

/// One review stage's findings and progress, saved as `review-<stage>.json`.
@Freezed(fromJson: false, toJson: false)
abstract class ReviewState with _$ReviewState {
  const factory ReviewState({
    required List<Finding> findings,
    @Default(false) bool posted,

    /// Every reviewer has returned; [reviewed] lists the steps that have.
    @Default(false) bool complete,
    @Default([]) List<String> reviewed,
  }) = _ReviewState;

  const ReviewState._();

  /// A file from before per-step reviews holds a finished review.
  factory ReviewState.fromJson(Map<String, Object?> j) => ReviewState(
    findings: [
      for (final f in (j['findings']! as List).cast<Map<String, Object?>>())
        Finding.fromJson(f),
    ],
    posted: j['posted'] == true,
    complete: j['complete'] != false,
    reviewed: [...?(j['reviewed'] as List?)?.cast<String>()],
  );

  Iterable<Finding> get confirmed => findings.where((f) => !f.refuted);

  /// Confirmed findings left to the human reviewer.
  Iterable<Finding> get deferred => confirmed.where((f) => f.deferred);

  Map<String, Object?> toJson() => {
    'posted': posted,
    'complete': complete,
    'reviewed': reviewed,
    'findings': [for (final f in findings) f.toJson()],
  };
}
