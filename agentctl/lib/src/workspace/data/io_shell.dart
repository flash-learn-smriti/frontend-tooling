import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../orchestrator/supervisor.dart';
import '../domain/process_control.dart';
import '../domain/shell.dart';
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
  }) async {
    if (timeout != null) {
      return _runWatched(executable, args, cwd: cwd, env: env, limit: timeout);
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
    required Duration limit,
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
    final out = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    final err = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    var timedOut = false;
    final timer = Timer(limit, () {
      timedOut = true;
      unawaited(control.killGroup(process.pid));
    });
    try {
      final code = await process.exitCode;
      // A killed group closes its pipes; a straggler that kept them must not
      // hold the run up.
      const patience = Duration(seconds: 5);
      final stdout = await out.timeout(patience, onTimeout: () => '');
      final stderr = await err.timeout(patience, onTimeout: () => '');
      return timedOut
          ? ProcResult(
              ProcResult.timedOutCode,
              stdout,
              '\n$executable timed out after ${limit.inSeconds}s and was killed',
            )
          : ProcResult(code, stdout, stderr);
    } finally {
      timer.cancel();
      supervisor?.unregister(process.pid);
    }
  }
}
