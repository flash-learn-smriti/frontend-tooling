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
import 'package:agentctl/src/workspace/domain/supervisor.dart';
import 'package:fpdart/fpdart.dart';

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

  @override
  Future<Either<Failure, AgentOutcome>> run(AgentSpec spec) async {
    supervisor?.guard();
    final Map<String, String> env = agentEnv(baseEnv, spec.env);
    final Process process;
    try {
      final bool grouped = Platform.isLinux;
      process = await Process.start(
        grouped ? 'setsid' : executable,
        <String>[
          if (grouped) ...<String>['--wait', executable],
          ...spec.args(),
        ],
        workingDirectory: worktree,
        environment: env,
        includeParentEnvironment: false,
      );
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
      final DateTime t = clock.now();
      final Duration? idle = idleLimit;
      final Duration? max = maxLimit;
      if (idle != null && t.difference(lastLine) > idle) {
        limitHit = 'idle';
      } else if (max != null && t.difference(started) > max) {
        limitHit = 'max';
      } else {
        return;
      }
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
            if (parser.leakedTools.isNotEmpty) {
              kill('tool_leak');
            } else if (limit != null && parser.streamed.total > limit) {
              kill('budget_exceeded');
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
