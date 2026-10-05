import 'dart:async';
import 'dart:io';

/// Thrown where work would start after [Supervisor.stop]: an interrupt ended
/// the run, and nothing may launch a new process.
class Interrupted implements Exception {
  const Interrupted();

  @override
  String toString() => 'interrupted';
}

/// Whether a process group led by [pid] still has a member.
Future<bool> _groupAlive(int pid) async =>
    (await Process.run('bash', [
      '-c',
      'kill -0 -- "-\$1"',
      '_',
      '$pid',
    ])).exitCode ==
    0;

/// Stops the process group led by [pid]: TERM, then KILL if it is still there
/// after [grace]. A child that did not become a group leader (no `setsid`)
/// is signalled by its pid instead.
Future<void> killGroup(
  int pid, {
  Duration grace = const Duration(seconds: 5),
}) async {
  Future<void> signal(String name, ProcessSignal fallback) async {
    final r = await Process.run('bash', [
      '-c',
      'kill -$name -- "-\$1"',
      '_',
      '$pid',
    ]);
    // No such group: the child never led one.
    if (r.exitCode != 0) Process.killPid(pid, fallback);
  }

  await signal('TERM', ProcessSignal.sigterm);
  final deadline = DateTime.now().add(grace);
  while (DateTime.now().isBefore(deadline)) {
    if (!await _groupAlive(pid)) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await signal('KILL', ProcessSignal.sigkill);
}

/// The children a run has started, so an interrupt can take them down.
/// Agents and gates run one at a time (W42).
class Supervisor {
  final _groups = <int>{};
  Future<void>? _stopped;

  bool get stopping => _stopped != null;

  /// Throws [Interrupted] once [stop] has been called.
  void guard() {
    if (stopping) throw const Interrupted();
  }

  /// Tracks the group led by [pid]. When [stop] already ran it is killed on
  /// the spot and [Interrupted] is thrown.
  void register(int pid) {
    if (stopping) {
      unawaited(killGroup(pid));
      throw const Interrupted();
    }
    _groups.add(pid);
  }

  void unregister(int pid) => _groups.remove(pid);

  /// Kills every registered group; later [guard] calls throw. Idempotent.
  Future<void> stop() => _stopped ??= Future.wait([
    for (final pid in _groups.toList()) killGroup(pid),
  ]);
}

/// Exit code of a run an interrupt ended (`128 + SIGINT`).
const interruptedExit = 130;

/// Runs [body] until it ends or SIGINT/SIGTERM arrive. A signal stops every
/// child of [supervisor] (the whole process group), calls [onInterrupt] to
/// leave a resumable record, and exits [interruptedExit]; whatever [body] was
/// waiting on is abandoned. [signals] and [exitProcess] are for tests.
Future<int> runInterruptible({
  required Supervisor supervisor,
  required Future<int> Function() body,
  required void Function() onInterrupt,
  Iterable<Stream<ProcessSignal>>? signals,
  void Function(int code) exitProcess = exit,
}) async {
  final streams = signals ?? _signalStreams();
  Future<void>? stopping;
  final subscriptions = [
    for (final stream in streams)
      stream.listen((_) {
        stopping ??= () async {
          await supervisor.stop();
          onInterrupt();
          exitProcess(interruptedExit);
        }();
      }),
  ];
  try {
    final code = await body();
    // The body may finish normally on the child that was killed: a signal
    // still ends the run.
    final handling = stopping;
    if (handling == null) return code;
    await handling;
    return interruptedExit;
  } on Interrupted {
    await supervisor.stop();
    onInterrupt();
    return interruptedExit;
  } catch (_) {
    // A child killed by the signal can fail the body in any way.
    final handling = stopping;
    if (handling == null) rethrow;
    await handling;
    return interruptedExit;
  } finally {
    for (final s in subscriptions) {
      await s.cancel();
    }
  }
}

List<Stream<ProcessSignal>> _signalStreams() {
  try {
    return [ProcessSignal.sigint.watch(), ProcessSignal.sigterm.watch()];
  } on SignalException {
    return const [];
  }
}
