// Holds the run lock at argv[0] until its stdin closes; the lock test starts it
// as a second process, because the OS lock is per process.
import 'dart:io';

import 'package:agentctl/src/orchestrator/locks.dart';

Future<void> main(List<String> args) async {
  final lock = RunLock.acquire(args.first);
  stdout.writeln('locked');
  await stdin.drain<void>();
  lock.release();
}
