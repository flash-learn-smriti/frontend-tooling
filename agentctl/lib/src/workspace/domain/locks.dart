import 'dart:io' show pid;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/entities/lock_record.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';

class RunLock {
  RunLock._(this._held);

  factory RunLock.acquire(
    String path, {
    required LockStore locks,
    required Clock clock,
  }) {
    final LockRecord record = LockRecord(pid: pid, started: clock.now());
    return RunLock._(locks.acquire(path, record).orThrow());
  }

  final HeldLock _held;

  String get path => _held.path;

  static List<RunLock> acquireAll(
    List<String> paths, {
    required LockStore locks,
    required Clock clock,
  }) {
    final List<RunLock> held = <RunLock>[];
    try {
      for (final String path in paths) {
        held.add(RunLock.acquire(path, locks: locks, clock: clock));
      }
    } on Object {
      for (final RunLock lock in held) {
        lock.release();
      }
      rethrow;
    }
    return held;
  }

  void release() => _held.release();
}
