import 'package:freezed_annotation/freezed_annotation.dart';

part 'old_entry.freezed.dart';

@freezed
abstract class OldEntry with _$OldEntry {
  const factory OldEntry({
    required String id,
    required String text,
    required int start,
    required int end,
    String? topic,
  }) = _OldEntry;
}
