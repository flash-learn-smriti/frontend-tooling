import 'dart:io' show pid;

import '../core/failure_bridge.dart';
import '../result.dart';
import '../workspace/data/io_lock_store.dart';
import '../workspace/data/system_clock.dart';
import '../workspace/domain/clock.dart';
import '../workspace/domain/entities/lock_record.dart';
import '../workspace/domain/lock_store.dart';

/// An exclusive OS lock on a file, held until [release] or the process dies.
/// The OS drops it with the process, so a crash leaves no stale lock to clean
/// up. The file holds the holder's pid and start time for the error message.
class RunLock {
  RunLock._(this._held);

  final HeldLock _held;

  String get path => _held.path;

  /// Takes the lock without waiting; [GateError] when another process holds it.
  static RunLock acquire(
    String path, {
    LockStore locks = const IoLockStore(),
    Clock clock = const SystemClock(),
  }) {
    final record = LockRecord(pid: pid, started: clock.now());
    return RunLock._(locks.acquire(path, record).orThrow());
  }

  /// Takes every lock in [paths] in order, or none: a failure releases the
  /// ones already held.
  static List<RunLock> acquireAll(
    List<String> paths, {
    LockStore locks = const IoLockStore(),
    Clock clock = const SystemClock(),
  }) {
    final held = <RunLock>[];
    try {
      for (final path in paths) {
        held.add(acquire(path, locks: locks, clock: clock));
      }
    } on Object {
      for (final lock in held) {
        lock.release();
      }
      rethrow;
    }
    return held;
  }

  void release() => _held.release();
}
