import 'dart:io';

import 'package:agentctl/src/workspace/data/io/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';

Future<void> main() async {
  final Supervisor supervisor = Supervisor(
    control: const IoProcessControl(SystemClock()),
  );
  final IoShell shell = IoShell(supervisor: supervisor);
  final int code = await runInterruptible(
    supervisor: supervisor,
    onInterrupt: () => stdout.writeln('recorded'),
    body: () async {
      stdout.writeln('started');
      await shell.runWithEnv('zsh', <String>[
        '-c',
        'sleep 31344 & wait',
      ], timeout: const Duration(minutes: 10));
      return 0;
    },
  );
  exit(code);
}
