// ponytail: The OS run lock is per process, so the lock test must hold it from
// a second process rather than from the same one.
import 'dart:io';

import 'package:agentctl/src/workspace/data/io/io_lock_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';

Future<void> main(List<String> args) async {
  final RunLock lock = RunLock.acquire(
    args.first,
    locks: const IoLockStore(),
    clock: const SystemClock(),
  );
  stdout.writeln('locked $pid');
  await stdin.drain<void>();
  lock.release();
}
