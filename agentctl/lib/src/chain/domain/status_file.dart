import 'dart:convert';
import 'dart:io' as io;

import '../../workspace/domain/clock.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/state_file.dart';
import 'entities/status_record.dart';

/// States after which a dead pid is expected.
const endedStates = {'halted', 'finished', 'interrupted'};

/// `status.json`: what a run is doing, so a human can tell a sleep from a
/// dead process (`agentctl status`). Written atomically (temp file, rename).
class StatusFile {
  StatusFile(
    this.path, {
    required this.clock,
    required this.files,
    int? pid,
    this.onWrite,
  }) : _pid = pid ?? io.pid;

  /// A heartbeat is written at most this often.
  static const heartbeat = Duration(seconds: 30);

  final String path;

  /// Called when [touch] wrote: the agent's stream is alive.
  final void Function()? onWrite;
  final Clock clock;
  final FileStore files;
  final int _pid;
  StatusRecord? _record;
  DateTime? _written;

  /// Sets the given fields and rewrites the file. A field not given keeps its
  /// value, except `until`, which only a sleep has.
  void update({
    String? chain,
    String? key,
    String? role,
    String? model,
    String? state,
    DateTime? until,
  }) {
    final t = clock.now();
    final previous = _record;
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

  /// A sign of life from the stream; writes at most every [heartbeat].
  void touch() {
    final last = _written;
    final record = _record;
    if (record == null || last == null) return;
    final t = clock.now();
    if (t.difference(last) < heartbeat) return;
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
  }) => readJson(path, (j) => j, files: files, clock: clock);
}

class StatusReport {
  const StatusReport(this.text, {required this.dead});

  final String text;

  /// The run claims to be working but its process is gone.
  final bool dead;
}

String _age(Duration d) {
  if (d.isNegative) return '0s';
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return [if (h > 0) '${h}h', if (h > 0 || m > 0) '${m}m', '${s}s'].join(' ');
}

/// What `agentctl status` prints for [status]. [alive] says whether a pid runs.
StatusReport renderStatus(
  Map<String, Object?> status, {
  required DateTime now,
  required bool Function(int pid) alive,
}) {
  final state = '${status['state']}';
  final procId = (status['pid'] as num?)?.toInt();
  final dead = !endedStates.contains(state) && procId != null && !alive(procId);
  final last = DateTime.tryParse('${status['last_event']}');
  final lines = [
    if (dead)
      'DEAD: pid $procId is no longer running (the state below is its last)'
    else if (state == 'sleeping')
      'sleeping until ${status['until']}'
    else
      state,
    for (final k in ['chain', 'key', 'role', 'model', 'pid', 'since'])
      if (status[k] != null) '$k: ${status[k]}',
    if (last != null) 'last event ${_age(now.difference(last))} ago',
  ];
  return StatusReport(lines.join('\n'), dead: dead);
}
