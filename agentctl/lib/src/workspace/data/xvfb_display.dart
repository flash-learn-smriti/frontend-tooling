import 'dart:async';
import 'dart:io';

import 'package:agentctl/src/workspace/domain/virtual_display.dart';

class XvfbDisplay implements VirtualDisplay {
  XvfbDisplay({
    required this.launch,
    required this.exists,
    required this.makeSocketDir,
    this.wait = const Duration(seconds: 10),
    this.poll = const Duration(milliseconds: 100),
    this.stopGrace = const Duration(seconds: 2),
  });

  factory XvfbDisplay.io() => XvfbDisplay(
    launch: (String exe, List<String> args, Map<String, String> env) =>
        Process.start(exe, args, environment: env),
    exists: (String path) =>
        FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound,
    makeSocketDir: (String dir) async {
      final ProcessResult result = await Process.run('mkdir', <String>[
        '-m',
        '1777',
        '-p',
        dir,
      ]);
      if (result.exitCode != 0) {
        throw StateError('${result.stderr}');
      }
    },
  );

  static const String _socketDir = '/tmp/.X11-unix';
  static const String _mesa = '/usr/share/glvnd/egl_vendor.d/50_mesa.json';

  final Future<Process> Function(
    String exe,
    List<String> args,
    Map<String, String> env,
  )
  launch;
  final bool Function(String path) exists;
  final Future<void> Function(String dir) makeSocketDir;
  final Duration wait;
  final Duration poll;
  final Duration stopGrace;
  Process? _process;

  @override
  Future<Map<String, String>> start() async {
    if (!exists(_socketDir)) {
      try {
        await makeSocketDir(_socketDir);
      } on Object catch (e) {
        throw _unavailable('cannot create $_socketDir: $e');
      }
    }
    int n = 99;
    while (exists('$_socketDir/X$n')) {
      n++;
    }
    final String socket = '$_socketDir/X$n';
    final Map<String, String> env = <String, String>{
      if (exists(_mesa)) '__EGL_VENDOR_LIBRARY_FILENAMES': _mesa,
    };
    final Process process;
    try {
      process = await launch('Xvfb', <String>[
        ':$n',
        '-screen',
        '0',
        '1920x1080x24',
        '-nolisten',
        'tcp',
      ], env);
    } on Object catch (e) {
      throw _unavailable('$e');
    }
    _process = process;
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    final Stopwatch watch = Stopwatch()..start();
    while (!exists(socket)) {
      if (watch.elapsed >= wait) {
        _process?.kill(ProcessSignal.sigkill);
        throw _unavailable('no $socket after ${wait.inMilliseconds} ms');
      }
      await Future<void>.delayed(poll);
    }
    return <String, String>{
      'DISPLAY': ':$n',
      'GDK_BACKEND': 'x11',
      'NO_AT_BRIDGE': '1',
    };
  }

  @override
  Future<void> stop() async {
    final Process? process = _process;
    if (process == null) {
      return;
    }
    _process = null;
    process.kill();
    bool exited = true;
    await process.exitCode.timeout(
      stopGrace,
      onTimeout: () {
        exited = false;
        return 0;
      },
    );
    if (!exited) {
      process.kill(ProcessSignal.sigkill);
    }
  }

  DisplayUnavailable _unavailable(String cause) =>
      DisplayUnavailable('Xvfb did not start ($cause); run mise run doctor');
}
