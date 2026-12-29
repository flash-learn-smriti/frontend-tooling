import 'dart:convert';
import 'dart:io' as io;

import 'package:agentctl/src/chain/domain/entities/status_record.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';

// quality-ignore: parameter-count — update takes optional record fields that callers set one or two at a time, most of them only state

const Set<String> endedStates = <String>{'halted', 'finished', 'interrupted'};

class StatusFile {
  StatusFile(
    this.path, {
    required this.clock,
    required this.files,
    int? pid,
    this.onWrite,
  }) : _pid = pid ?? io.pid;

  static const Duration heartbeat = Duration(seconds: 30);

  final String path;

  final void Function()? onWrite;
  final Clock clock;
  final FileStore files;
  final int _pid;
  StatusRecord? _record;
  DateTime? _written;

  void update({
    String? chain,
    String? key,
    String? role,
    String? model,
    String? state,
    DateTime? until,
  }) {
    final DateTime t = clock.now();
    final StatusRecord? previous = _record;
    _record = StatusRecord(
      pid: _pid,
      since: t,
      chain: chain ?? previous?.chain,
      key: key ?? previous?.key,
      role: role ?? previous?.role,
      model: model ?? previous?.model,
      state: state ?? previous?.state,
      until: until,
      lastEvent: t,
    );
    _write(t);
  }

  void touch() {
    final DateTime? last = _written;
    final StatusRecord? record = _record;
    if (record == null || last == null) {
      return;
    }
    final DateTime t = clock.now();
    if (t.difference(last) < heartbeat) {
      return;
    }
    _record = record.copyWith(lastEvent: t);
    _write(t);
    onWrite?.call();
  }

  void _write(DateTime t) {
    writeAtomic(path, jsonEncode(_record!.toJson()), files: files);
    _written = t;
  }

  static StatusRecord? load(
    String path, {
    required FileStore files,
    required Clock clock,
  }) => readJson(path, StatusRecord.fromJson, files: files, clock: clock);

  static Map<String, Object?>? read(
    String path, {
    required FileStore files,
    required Clock clock,
  }) =>
      readJson(path, (Map<String, Object?> j) => j, files: files, clock: clock);
}

class StatusReport {
  const StatusReport(this.text, {required this.dead});

  final String text;

  final bool dead;
}

String _age(Duration d) {
  if (d.isNegative) {
    return '0s';
  }
  final int h = d.inHours;
  final int m = d.inMinutes % 60;
  final int s = d.inSeconds % 60;
  return <String>[
    if (h > 0) '${h}h',
    if (h > 0 || m > 0) '${m}m',
    '${s}s',
  ].join(' ');
}

StatusReport renderStatus(
  Map<String, Object?> status, {
  required DateTime now,
  required bool Function(int pid) alive,
}) {
  final String state = '${status['state']}';
  final int? procId = (status['pid'] as num?)?.toInt();
  final bool dead =
      !endedStates.contains(state) && procId != null && !alive(procId);
  final DateTime? last = DateTime.tryParse('${status['last_event']}');
  final List<String> lines = <String>[
    if (dead)
      'DEAD: pid $procId is no longer running (the state below is its last)'
    else if (state == 'sleeping')
      'sleeping until ${status['until']}'
    else
      state,
    for (final String k in <String>[
      'chain',
      'key',
      'role',
      'model',
      'pid',
      'since',
    ])
      if (status[k] != null) '$k: ${status[k]}',
    if (last != null) 'last event ${_age(now.difference(last))} ago',
  ];
  return StatusReport(lines.join('\n'), dead: dead);
}
