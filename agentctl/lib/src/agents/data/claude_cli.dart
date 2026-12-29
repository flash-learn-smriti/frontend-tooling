import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/process_group.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';
import 'package:fpdart/fpdart.dart';

// quality-ignore: computational-isolation — run's stdout forEach calls sink.writeln (the write prefix) for each transcript line, and that write must precede the parser feed and limit checks for the same line, so it stays in the loop.
// quality-ignore: dependency-fan-out — ClaudeCli needs the clock, process control, file store and supervisor to run a process, plus its per-run limits and callbacks.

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

  final String executable;
  final Duration? idleLimit;
  final Duration? maxLimit;
  final Supervisor? supervisor;

  final void Function()? onActivity;

  final Duration watchEvery;

  static Map<String, String> agentEnv(
    Map<String, String> base,
    Map<String, String> spec,
  ) =>
      <String, String>{
          ...base,
          ...spec,
          'FLUTTER_SUPPRESS_ANALYTICS': 'true',
          'DO_NOT_TRACK': '1',
        }
        ..remove('XDG_RUNTIME_DIR')
        ..remove('DISABLE_AUTO_COMPACT')
        ..remove('DISABLE_COMPACT');

  Future<Process> _spawn(AgentSpec spec, Map<String, String> env) {
    final GroupedCommand command = groupedCommand(executable, spec.args());
    return Process.start(
      command.executable,
      command.args,
      workingDirectory: worktree,
      environment: env,
      includeParentEnvironment: false,
    );
  }

  @override
  Future<Either<Failure, AgentOutcome>> run(AgentSpec spec) async {
    supervisor?.guard();
    final Map<String, String> env = agentEnv(baseEnv, spec.env);
    final Process process;
    try {
      process = await _spawn(spec, env);
    } on ProcessException catch (e) {
      return Left<Failure, AgentOutcome>(
        Failure.process(executable, 127, e.message),
      );
    }
    supervisor?.register(process.pid);
    unawaited(process.stdin.close());
    final LineSink sink = files
        .openAppend(transcriptPath(spec.sessionId))
        .orThrow();
    final StreamParser parser = StreamParser(
      spec.sessionId,
      root: worktree,
      onEvent: (String s) => log?.call('      · $s'),
    );
    final StringBuffer stderr = StringBuffer();
    final Future<void> errDone = process.stderr
        .transform(utf8.decoder)
        .forEach(stderr.write);
    String? killedFor;
    String? limitHit;
    final DateTime started = clock.now();
    DateTime lastLine = started;
    void kill(String reason) {
      killedFor = reason;
      log?.call(
        '      · killed: $reason${limitHit == null ? '' : ' ($limitHit)'}',
      );
      unawaited(control.killGroup(process.pid));
    }

    final Timer watchdog = Timer.periodic(watchEvery, (_) {
      if (killedFor != null) {
        return;
      }
      final String? breach = _timeBreach(
        clock.now(),
        lastLine: lastLine,
        started: started,
        idle: idleLimit,
        max: maxLimit,
      );
      if (breach == null) {
        return;
      }
      limitHit = breach;
      kill('timeout');
    });
    final int? limit = spec.tokenLimit;
    try {
      await process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .forEach((String line) {
            lastLine = clock.now();
            onActivity?.call();
            sink.writeln(line);
            parser.add(line);
            if (killedFor != null) {
              return;
            }
            final String? breach = _outputBreach(parser, limit);
            if (breach != null) {
              kill(breach);
            }
          });
      await errDone;
      final int code = await process.exitCode;
      if (stderr.isNotEmpty) {
        sink.writeln('# stderr: $stderr');
      }
      await sink.close();
      return Right<Failure, AgentOutcome>(
        parser.outcome(code, killedFor: killedFor, limit: limitHit),
      );
    } finally {
      watchdog.cancel();
      supervisor?.unregister(process.pid);
    }
  }
}

String? _timeBreach(
  DateTime now, {
  required DateTime lastLine,
  required DateTime started,
  required Duration? idle,
  required Duration? max,
}) {
  if (idle != null && now.difference(lastLine) > idle) {
    return 'idle';
  }
  if (max != null && now.difference(started) > max) {
    return 'max';
  }
  return null;
}

String? _outputBreach(StreamParser parser, int? limit) {
  if (parser.leakedTools.isNotEmpty) {
    return 'tool_leak';
  }
  if (limit != null && parser.streamed.total > limit) {
    return 'budget_exceeded';
  }
  return null;
}
