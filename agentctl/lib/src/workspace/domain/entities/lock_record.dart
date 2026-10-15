import 'package:freezed_annotation/freezed_annotation.dart';

part 'lock_record.freezed.dart';

/// The content of a lock file: the holder's pid and start time.
@Freezed(fromJson: false, toJson: false)
abstract class LockRecord with _$LockRecord {
  const LockRecord._();

  const factory LockRecord({required int pid, required DateTime started}) =
      _LockRecord;

  Map<String, Object?> toJson() => {
    'pid': pid,
    'started': started.toUtc().toIso8601String(),
  };
}
