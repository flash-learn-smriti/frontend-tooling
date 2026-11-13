import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'amendment.freezed.dart';

@freezed
abstract class Amendment with _$Amendment {
  const factory Amendment({
    required String summary,
    required Map<String, String> edits,
  }) = _Amendment;

  /// The plan-amender's structured result, or the refusal reason.
  static Either<String, Amendment> fromResult(Map<String, Object?> result) {
    final summary = _text(result['summary']);
    if (result['status'] != 'amended') {
      return Left('the plan-amender could not amend the step: $summary');
    }
    final raw = result['edits'];
    final list = raw is List ? raw : const <Object?>[];
    if (list.isEmpty) return const Left('the plan-amender returned no edit');
    final edits = <String, String>{};
    for (final item in list) {
      final map = item is Map ? item : const <Object?, Object?>{};
      final path = _text(map['path']);
      if (path.isEmpty) {
        return const Left('the plan-amender returned an edit with no path');
      }
      if (edits.containsKey(path)) {
        return Left('the plan-amender edited $path twice');
      }
      edits[path] = _text(map['content']);
    }
    return Right(Amendment(summary: summary, edits: edits));
  }

  static String _text(Object? value) => value is String ? value : '';
}
