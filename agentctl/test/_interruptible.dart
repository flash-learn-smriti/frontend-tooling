// Runs a long gate-like command under runInterruptible with the real signals;
// supervision_test.dart sends it SIGTERM and checks nothing is left running.
import 'dart:io';

import 'package:agentctl/src/workspace/data/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';

Future<void> main() async {
  final supervisor = Supervisor(control: const IoProcessControl(SystemClock()));
  final shell = IoShell(supervisor: supervisor);
  final code = await runInterruptible(
    supervisor: supervisor,
    onInterrupt: () => stdout.writeln('recorded'),
    body: () async {
      stdout.writeln('started');
      await shell.runWithEnv('bash', [
        '-c',
        'sleep 31344 & wait',
      ], timeout: const Duration(minutes: 10));
      return 0;
    },
  );
  exit(code);
}
