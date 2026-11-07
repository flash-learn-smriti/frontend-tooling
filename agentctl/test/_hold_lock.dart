// Holds the run lock at argv[0] until its stdin closes; the lock test starts it
// as a second process, because the OS lock is per process.
import 'dart:io';

import 'package:agentctl/src/workspace/data/io_lock_store.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';

Future<void> main(List<String> args) async {
  final lock = RunLock.acquire(
    args.first,
    locks: const IoLockStore(),
    clock: const SystemClock(),
  );
  stdout.writeln('locked');
  await stdin.drain<void>();
  lock.release();
}
