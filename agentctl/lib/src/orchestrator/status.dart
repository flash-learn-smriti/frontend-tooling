import 'dart:convert';
import 'dart:io' as io;

import 'state_file.dart';

/// States after which a dead pid is expected.
const endedStates = {'halted', 'finished', 'interrupted'};

/// `status.json`: what a run is doing, so a human can tell a sleep from a
/// dead process (`agentctl status`). Written atomically (temp file, rename).
class StatusFile {
  StatusFile(this.path, {DateTime Function()? now, int? pid, this.onWrite})
    : _now = now ?? DateTime.now,
      _pid = pid ?? io.pid;

  /// A heartbeat is written at most this often.
  static const heartbeat = Duration(seconds: 30);

  final String path;

  /// Called when [touch] wrote: the agent's stream is alive.
  final void Function()? onWrite;
  final DateTime Function() _now;
  final int _pid;
  final _fields = <String, Object?>{};
  DateTime? _written;

  String _iso(DateTime t) => t.toUtc().toIso8601String();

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
    final t = _now();
    _fields
      ..['pid'] = _pid
      ..['since'] = _iso(t)
      ..remove('until');
    for (final (k, v) in [
      ('chain', chain),
      ('key', key),
      ('role', role),
      ('model', model),
      ('state', state),
    ]) {
      if (v != null) _fields[k] = v;
    }
    if (until != null) _fields['until'] = _iso(until);
    _write(t);
  }

  /// A sign of life from the stream; writes at most every [heartbeat].
  void touch() {
    final last = _written;
    if (_fields.isEmpty || last == null) return;
    final t = _now();
    if (t.difference(last) < heartbeat) return;
    _write(t);
    onWrite?.call();
  }

  void _write(DateTime t) {
    _fields['last_event'] = _iso(t);
    writeAtomic(path, jsonEncode(_fields));
    _written = t;
  }

  static Map<String, Object?>? read(String path) => readJson(path, (j) => j);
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

/// Whether process [procId] exists.
bool processAlive(int procId) =>
    io.Process.runSync('kill', ['-0', '$procId']).exitCode == 0;
