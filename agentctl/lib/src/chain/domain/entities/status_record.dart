import 'package:freezed_annotation/freezed_annotation.dart';

part 'status_record.freezed.dart';

@Freezed(fromJson: false, toJson: false)
abstract class StatusRecord with _$StatusRecord {
  const factory StatusRecord({
    required int pid,
    required DateTime since,
    required DateTime lastEvent,
    String? chain,
    String? key,
    String? role,
    String? model,
    String? state,
    DateTime? until,
  }) = _StatusRecord;
  const StatusRecord._();

  factory StatusRecord.fromJson(Map<String, Object?> j) {
    final DateTime epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return StatusRecord(
      pid: (j['pid'] as num?)?.toInt() ?? 0,
      since: DateTime.tryParse('${j['since']}') ?? epoch,
      chain: j['chain'] as String?,
      key: j['key'] as String?,
      role: j['role'] as String?,
      model: j['model'] as String?,
      state: j['state'] as String?,
      until: DateTime.tryParse('${j['until']}'),
      lastEvent: DateTime.tryParse('${j['last_event']}') ?? epoch,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'pid': pid,
    'since': since.toUtc().toIso8601String(),
    if (chain != null) 'chain': chain,
    if (key != null) 'key': key,
    if (role != null) 'role': role,
    if (model != null) 'model': model,
    if (state != null) 'state': state,
    if (until != null) 'until': until!.toUtc().toIso8601String(),
    'last_event': lastEvent.toUtc().toIso8601String(),
  };
}
