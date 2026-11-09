import 'package:freezed_annotation/freezed_annotation.dart';

part 'old_entry.freezed.dart';

/// One parsed acceptance bullet or decision row of a pre-format-4 spec.
@freezed
abstract class OldEntry with _$OldEntry {
  const factory OldEntry({
    required String id,
    String? topic,
    required String text,
    required int start,
    required int end,
  }) = _OldEntry;
}
