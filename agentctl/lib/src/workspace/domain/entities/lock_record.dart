import 'package:freezed_annotation/freezed_annotation.dart';

part 'lock_record.freezed.dart';

@Freezed(fromJson: false, toJson: false)
abstract class LockRecord with _$LockRecord {
  const factory LockRecord({required int pid, required DateTime started}) =
      _LockRecord;
  const LockRecord._();

  Map<String, Object?> toJson() => <String, Object?>{
    'pid': pid,
    'started': started.toUtc().toIso8601String(),
  };
}
