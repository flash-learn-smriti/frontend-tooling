import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'review_state.freezed.dart';

const List<String> reviewStateStages = <String>['spec', 'quality', 'clone'];

@Freezed(fromJson: false, toJson: false)
abstract class ReviewState with _$ReviewState {
  const factory ReviewState({
    required List<Finding> findings,
    @Default(false) bool posted,

    @Default(false) bool complete,
    @Default(<String>[]) List<String> reviewed,
  }) = _ReviewState;

  const ReviewState._();

  factory ReviewState.fromJson(Map<String, Object?> j) => ReviewState(
    findings: <Finding>[
      for (final Map<String, Object?> f
          in (j['findings']! as List<Object?>).cast<Map<String, Object?>>())
        Finding.fromJson(f),
    ],
    posted: j['posted'] == true,
    complete: j['complete'] != false,
    reviewed: <String>[...?(j['reviewed'] as List<Object?>?)?.cast<String>()],
  );

  Iterable<Finding> get confirmed => findings.where((Finding f) => !f.refuted);

  Iterable<Finding> get deferred => confirmed.where((Finding f) => f.deferred);

  Map<String, Object?> toJson() => <String, Object?>{
    'posted': posted,
    'complete': complete,
    'reviewed': reviewed,
    'findings': <Map<String, Object?>>[
      for (final Finding f in findings) f.toJson(),
    ],
  };
}
