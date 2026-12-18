import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/workspace/data/io_process_control.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';

class IoShell implements Shell {
  const IoShell({
    this.supervisor,
    this.control = const IoProcessControl(SystemClock()),
  });

  final Supervisor? supervisor;
  final ProcessControl control;

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) async {
    if (timeout != null || settle != null) {
      return _runWatched(
        executable,
        args,
        cwd: cwd,
        env: env,
        limit: timeout,
        settle: settle,
      );
    }
    final ProcessResult result;
    try {
      result = await Process.run(
        executable,
        args,
        workingDirectory: cwd,
        environment: env.isEmpty ? null : env,
        runInShell: Platform.isWindows,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
    } on ProcessException catch (e) {
      return ProcResult(127, '', e.message);
    }
    return ProcResult(
      result.exitCode,
      result.stdout as String,
      result.stderr as String,
    );
  }

  Future<ProcResult> _runWatched(
    String executable,
    List<String> args, {
    required String? cwd,
    required Map<String, String> env,
    required Duration? limit,
    required Settle? settle,
  }) async {
    supervisor?.guard();
    final bool grouped = Platform.isLinux;
    final Process process;
    try {
      process = await Process.start(
        grouped ? 'setsid' : executable,
        <String>[
          if (grouped) ...<String>['--wait', executable],
          ...args,
        ],
        workingDirectory: cwd,
        environment: env.isEmpty ? null : env,
        runInShell: Platform.isWindows,
      );
    } on ProcessException catch (e) {
      return ProcResult(127, '', e.message);
    }
    supervisor?.register(process.pid);
    Timer? settleTimer;
    bool settled = false;
    final ({Future<void> done, StringBuffer text}) out = _collect(
      process.stdout,
      onLine: settle == null
          ? null
          : (String line) {
              if (settleTimer != null || !line.contains(settle.line)) {
                return;
              }
              settleTimer = Timer(settle.grace, () {
                settled = true;
                unawaited(control.killGroup(process.pid));
              });
            },
    );
    final ({Future<void> done, StringBuffer text}) err = _collect(
      process.stderr,
    );
    bool timedOut = false;
    final Timer? timer = limit == null
        ? null
        : Timer(limit, () {
            timedOut = true;
            unawaited(control.killGroup(process.pid));
          });
    try {
      final int code = await process.exitCode;
      const Duration patience = Duration(seconds: 5);
      await out.done.timeout(patience, onTimeout: () {});
      await err.done.timeout(patience, onTimeout: () {});
      final String stdout = '${out.text}';
      final String stderr = '${err.text}';
      return timedOut
          ? ProcResult(
              ProcResult.timedOutCode,
              stdout,
              '\n$executable timed out after ${limit!.inSeconds}s and was killed',
            )
          : ProcResult(settled ? ProcResult.settledCode : code, stdout, stderr);
    } finally {
      timer?.cancel();
      settleTimer?.cancel();
      supervisor?.unregister(process.pid);
    }
  }

  static ({Future<void> done, StringBuffer text}) _collect(
    Stream<List<int>> bytes, {
    void Function(String line)? onLine,
  }) {
    final StringBuffer text = StringBuffer();
    String partial = '';
    final Future<void> done = bytes
        .transform(const Utf8Decoder(allowMalformed: true))
        .forEach((String chunk) {
          text.write(chunk);
          if (onLine == null) {
            return;
          }
          final List<String> lines = '$partial$chunk'.split('\n');
          partial = lines.removeLast();
          lines.forEach(onLine);
        });
    return (done: done, text: text);
  }
}
