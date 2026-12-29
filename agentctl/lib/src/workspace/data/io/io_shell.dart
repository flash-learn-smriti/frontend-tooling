import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/workspace/data/io/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/process_group.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';
import 'package:path/path.dart' as p;

// quality-ignore: parameter-count — _runWatched is the private worker behind runWithEnv and takes exactly what that port method receives.
// quality-ignore: dependency-fan-out — IoShell is the dart:io adapter of Shell, and the supervisor and process control serve only its watched runs.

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
        runInShell: _runInShell(executable, env),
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

  static bool _runInShell(String executable, Map<String, String> env) =>
      needsWindowsShell(
        executable,
        windows: Platform.isWindows,
        path: _pathOf(env),
      );

  static String? _pathOf(Map<String, String> env) {
    for (final Map<String, String> vars in <Map<String, String>>[
      env,
      Platform.environment,
    ]) {
      for (final MapEntry<String, String> e in vars.entries) {
        if (e.key.toUpperCase() == 'PATH') {
          return e.value;
        }
      }
    }
    return null;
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
    final GroupedCommand command = groupedCommand(executable, args);
    final Process process;
    try {
      process = await Process.start(
        command.executable,
        command.args,
        workingDirectory: cwd,
        environment: env.isEmpty ? null : env,
        runInShell: _runInShell(command.executable, env),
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

/// Whether a Windows child must go through `cmd.exe`. CreateProcess runs `.exe`
/// files directly and passes arguments through intact, so the shell is needed
/// only for `.bat`/`.cmd` tools (a bare `flutter` resolves to `flutter.bat`).
/// The shell truncates a multi-line argument, such as a commit message, at its
/// first newline.
bool needsWindowsShell(
  String executable, {
  required bool windows,
  required String? path,
}) {
  if (!windows) {
    return false;
  }
  final String ext = p.extension(executable).toLowerCase();
  if (ext == '.bat' || ext == '.cmd') {
    return true;
  }
  if (ext.isNotEmpty) {
    return false;
  }
  if (executable.contains(r'\') || executable.contains('/')) {
    return !File('$executable.exe').existsSync();
  }
  for (final String dir in (path ?? '').split(';')) {
    if (dir.isNotEmpty && File(p.join(dir, '$executable.exe')).existsSync()) {
      return false;
    }
  }
  return true;
}
