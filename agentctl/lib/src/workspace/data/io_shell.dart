import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/process_control.dart';
import '../domain/shell.dart';
import '../domain/supervisor.dart';
import 'io_process_control.dart';
import 'system_clock.dart';

class IoShell implements Shell {
  /// A [supervisor] tracks every process that has a timeout, so an interrupt
  /// can take it down.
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
    Map<String, String> env = const {},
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

  /// Runs in its own session (`setsid`) so the child and everything it spawns
  /// are one process group, which [control] takes down whole.
  Future<ProcResult> _runWatched(
    String executable,
    List<String> args, {
    required String? cwd,
    required Map<String, String> env,
    required Duration? limit,
    required Settle? settle,
  }) async {
    supervisor?.guard();
    final grouped = Platform.isLinux;
    final Process process;
    try {
      process = await Process.start(
        grouped ? 'setsid' : executable,
        [
          if (grouped) ...['--wait', executable],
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
    var settled = false;
    final out = _collect(
      process.stdout,
      onLine: settle == null
          ? null
          : (line) {
              if (settleTimer != null || !line.contains(settle.line)) return;
              settleTimer = Timer(settle.grace, () {
                settled = true;
                unawaited(control.killGroup(process.pid));
              });
            },
    );
    final err = _collect(process.stderr);
    var timedOut = false;
    final timer = limit == null
        ? null
        : Timer(limit, () {
            timedOut = true;
            unawaited(control.killGroup(process.pid));
          });
    try {
      final code = await process.exitCode;
      // A killed group closes its pipes; a straggler that kept them must not
      // hold the run up.
      const patience = Duration(seconds: 5);
      await out.done.timeout(patience, onTimeout: () {});
      await err.done.timeout(patience, onTimeout: () {});
      final stdout = '${out.text}';
      final stderr = '${err.text}';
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

  /// [bytes] decoded, with each complete line also handed to [onLine] as it
  /// arrives. The text read so far survives a stream that never closes.
  static ({Future<void> done, StringBuffer text}) _collect(
    Stream<List<int>> bytes, {
    void Function(String line)? onLine,
  }) {
    final text = StringBuffer();
    var partial = '';
    final done = bytes
        .transform(const Utf8Decoder(allowMalformed: true))
        .forEach((chunk) {
          text.write(chunk);
          if (onLine == null) return;
          final lines = '$partial$chunk'.split('\n');
          partial = lines.removeLast();
          lines.forEach(onLine);
        });
    return (done: done, text: text);
  }
}
