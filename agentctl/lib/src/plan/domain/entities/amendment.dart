import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'amendment.freezed.dart';

@freezed
abstract class Amendment with _$Amendment {
  const factory Amendment({
    required String summary,
    required Map<String, String> edits,
  }) = _Amendment;

  static Either<String, Amendment> fromResult(Map<String, Object?> result) {
    final String summary = _text(result['summary']);
    if (result['status'] != 'amended') {
      return Left<String, Amendment>(
        'the plan-amender could not amend the step: $summary',
      );
    }
    final Object? raw = result['edits'];
    final List<Object?> list = raw is List ? raw : const <Object?>[];
    if (list.isEmpty) {
      return const Left<String, Amendment>('the plan-amender returned no edit');
    }
    final Map<String, String> edits = <String, String>{};
    for (final Object? item in list) {
      final Map<Object?, Object?> map = item is Map
          ? item
          : const <Object?, Object?>{};
      final String path = _text(map['path']);
      if (path.isEmpty) {
        return const Left<String, Amendment>(
          'the plan-amender returned an edit with no path',
        );
      }
      if (edits.containsKey(path)) {
        return Left<String, Amendment>('the plan-amender edited $path twice');
      }
      edits[path] = _text(map['content']);
    }
    return Right<String, Amendment>(Amendment(summary: summary, edits: edits));
  }

  static String _text(Object? value) => value is String ? value : '';
}
