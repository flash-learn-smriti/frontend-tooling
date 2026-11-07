import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fpdart/fpdart.dart';

import '../../core/failure.dart';
import '../../core/failure_bridge.dart';
import '../../workspace/domain/clock.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/process_control.dart';
import '../../workspace/domain/supervisor.dart';
import '../domain/agent_runner.dart';
import '../domain/stream_parser.dart';

/// Runs `claude -p` in the worktree, streaming a one-line summary of each tool
/// call to [log] and the raw transcript to [transcriptPath].
///
/// The agent runs in its own process group (`setsid`), so a kill reaches the
/// Bash commands it started too. A watchdog kills it when its stream is silent
/// for [idleLimit] or the launch outlasts [maxLimit].
class ClaudeCli implements AgentRunner {
  ClaudeCli({
    required this.worktree,
    required this.baseEnv,
    required this.transcriptPath,
    required this.clock,
    required this.control,
    required this.files,
    this.log,
    this.executable = 'claude',
    this.idleLimit,
    this.maxLimit,
    this.supervisor,
    this.onActivity,
    this.watchEvery = const Duration(seconds: 5),
  });

  final String worktree;
  final Map<String, String> baseEnv;
  final String Function(String session) transcriptPath;
  final Clock clock;
  final ProcessControl control;
  final FileStore files;
  final void Function(String line)? log;

  /// The program to launch; tests point it at a script.
  final String executable;
  final Duration? idleLimit;
  final Duration? maxLimit;
  final Supervisor? supervisor;

  /// Called for every line the agent writes: a sign of life.
  final void Function()? onActivity;

  /// How often the watchdog looks at the clock.
  final Duration watchEvery;

  /// Auto-compaction stays on: a long run summarizes its context instead of
  /// overflowing it.
  static Map<String, String> agentEnv(
    Map<String, String> base,
    Map<String, String> spec,
  ) =>
      {
          ...base,
          ...spec,
          // The Flutter tool reports to google-analytics.com; agents are offline.
          'FLUTTER_SUPPRESS_ANALYTICS': 'true',
          'DO_NOT_TRACK': '1',
        }
        ..remove('XDG_RUNTIME_DIR')
        ..remove('DISABLE_AUTO_COMPACT')
        ..remove('DISABLE_COMPACT');

  @override
  Future<Either<Failure, AgentOutcome>> run(AgentSpec spec) async {
    supervisor?.guard();
    final env = agentEnv(baseEnv, spec.env);
    final Process process;
    try {
      process = await Process.start(
        'setsid',
        ['--wait', executable, ...spec.args()],
        workingDirectory: worktree,
        environment: env,
        includeParentEnvironment: false,
      );
    } on ProcessException catch (e) {
      return Left(Failure.process(executable, 127, e.message));
    }
    supervisor?.register(process.pid);
    unawaited(process.stdin.close());
    final sink = files.openAppend(transcriptPath(spec.sessionId)).orThrow();
    final parser = StreamParser(
      spec.sessionId,
      root: worktree,
      onEvent: (s) => log?.call('      · $s'),
    );
    final stderr = StringBuffer();
    final errDone = process.stderr
        .transform(utf8.decoder)
        .forEach(stderr.write);
    String? killedFor;
    String? limitHit;
    final started = clock.now();
    var lastLine = started;
    void kill(String reason) {
      killedFor = reason;
      log?.call(
        '      · killed: $reason${limitHit == null ? '' : ' ($limitHit)'}',
      );
      unawaited(control.killGroup(process.pid));
    }

    final watchdog = Timer.periodic(watchEvery, (_) {
      if (killedFor != null) return;
      final t = clock.now();
      final idle = idleLimit, max = maxLimit;
      if (idle != null && t.difference(lastLine) > idle) {
        limitHit = 'idle';
      } else if (max != null && t.difference(started) > max) {
        limitHit = 'max';
      } else {
        return;
      }
      kill('timeout');
    });
    final limit = spec.tokenLimit;
    try {
      await process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .forEach((line) {
            lastLine = clock.now();
            onActivity?.call();
            sink.writeln(line);
            parser.add(line);
            if (killedFor != null) return;
            if (parser.leakedTools.isNotEmpty) {
              kill('tool_leak');
            } else if (limit != null && parser.streamed.total > limit) {
              kill('budget_exceeded');
            }
          });
      await errDone;
      final code = await process.exitCode;
      if (stderr.isNotEmpty) sink.writeln('# stderr: $stderr');
      await sink.close();
      return Right(parser.outcome(code, killedFor: killedFor, limit: limitHit));
    } finally {
      watchdog.cancel();
      supervisor?.unregister(process.pid);
    }
  }
}
