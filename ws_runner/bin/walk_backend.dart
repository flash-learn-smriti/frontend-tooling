import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln(
      'Usage: walk_backend.dart <compose-file> <command> [arguments...]',
    );
    exitCode = 2;
    return;
  }

  final String project =
      'routewalk$pid${DateTime.now().microsecondsSinceEpoch}${Random.secure().nextInt(1 << 32)}';
  final List<String> compose = <String>[
    'compose',
    '-f',
    args[0],
    '-p',
    project,
  ];
  Process? active;
  Timer? killTimer;
  int? interrupted;
  bool cleaning = false;
  final Completer<void> interruption = Completer<void>();
  final List<StreamSubscription<ProcessSignal>> signals =
      <StreamSubscription<ProcessSignal>>[];
  for (final (ProcessSignal signal, int code) in <(ProcessSignal, int)>[
    (ProcessSignal.sigint, 130),
    (ProcessSignal.sigterm, 143),
  ]) {
    if (Platform.isWindows && signal == ProcessSignal.sigterm) {
      continue;
    }
    signals.add(
      signal.watch().listen((_) {
        interrupted ??= code;
        if (!interruption.isCompleted) {
          interruption.complete();
        }
        if (!cleaning) {
          final Process? process = active;
          process?.kill();
          if (process != null) {
            killTimer?.cancel();
            killTimer = Timer(
              const Duration(seconds: 2),
              () => process.kill(ProcessSignal.sigkill),
            );
          }
        }
      }),
    );
  }

  Future<(int, String)> run(
    String executable,
    List<String> arguments, {
    Duration? timeout,
    bool capture = false,
    String? backendUrl,
  }) async {
    final Process process = await Process.start(
      executable,
      arguments,
      runInShell:
          Platform.isWindows &&
          RegExp(r'\.(bat|cmd)$', caseSensitive: false).hasMatch(executable),
      environment: backendUrl == null
          ? null
          : <String, String>{'WALK_BACKEND_URL': backendUrl},
    );
    active = process;
    if (interrupted != null && !cleaning) {
      process.kill();
      killTimer = Timer(
        const Duration(seconds: 2),
        () => process.kill(ProcessSignal.sigkill),
      );
    }
    final StringBuffer output = StringBuffer();
    final Completer<void> outDone = Completer<void>();
    final Completer<void> errDone = Completer<void>();
    final StreamSubscription<String> out = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen((String data) {
          if (capture) {
            output.write(data);
          } else {
            stdout.write(data);
          }
        }, onDone: outDone.complete);
    final StreamSubscription<String> err = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(stderr.write, onDone: errDone.complete);
    int code;
    bool timedOut = false;
    try {
      code = timeout == null
          ? await process.exitCode
          : await process.exitCode.timeout(timeout);
    } on TimeoutException {
      stderr.writeln('$executable timed out');
      timedOut = true;
      process.kill(ProcessSignal.sigkill);
      code = await process.exitCode;
      if (code == 0) {
        code = 1;
      }
    } finally {
      killTimer?.cancel();
      active = null;
    }
    final Future<void> drained = Future.wait(<Future<void>>[
      outDone.future,
      errDone.future,
    ]).then((_) {});
    if (cleaning && !timedOut) {
      await drained.timeout(
        timeout ?? const Duration(seconds: 60),
        onTimeout: () {},
      );
    } else if (!timedOut) {
      await Future.any(<Future<void>>[drained, interruption.future]);
    }
    await out.cancel();
    await err.cancel();
    return (code, output.toString());
  }

  int result = 1;
  try {
    final (int up, _) = await run('docker', <String>[
      ...compose,
      'up',
      '-d',
      '--wait',
      '--wait-timeout',
      '90',
    ], timeout: const Duration(seconds: 120));
    if (up == 0 && interrupted == null) {
      final (int portCode, String portOutput) = await run(
        'docker',
        <String>[...compose, 'port', 'gateway', '80'],
        timeout: const Duration(seconds: 15),
        capture: true,
      );
      final RegExpMatch? match = RegExp(r':(\d+)\s*$').firstMatch(portOutput);
      final int? port = match == null ? null : int.tryParse(match[1]!);
      if (portCode == 0 &&
          port != null &&
          port > 0 &&
          port <= 65535 &&
          interrupted == null) {
        (result, _) = await run(
          args[1],
          args.sublist(2),
          backendUrl: 'http://127.0.0.1:$port',
        );
      } else {
        stderr.writeln('Could not discover gateway port');
      }
    }
  } on Object catch (error) {
    stderr.writeln('Backend launch failed: $error');
  } finally {
    cleaning = true;
    try {
      final (int down, _) = await run('docker', <String>[
        ...compose,
        'down',
        '-v',
      ], timeout: const Duration(seconds: 60));
      if (down != 0 && result == 0) {
        result = down;
      }
    } on Object catch (error) {
      stderr.writeln('Backend cleanup failed: $error');
      if (result == 0) {
        result = 1;
      }
    }
    for (final StreamSubscription<ProcessSignal> signal in signals) {
      await signal.cancel();
    }
  }
  exitCode = interrupted ?? result;
}
