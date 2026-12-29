import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: cohesion — IoProcessControl implements the whole ProcessControl port, so signalling, liveness and the user probes sit in one class.

@LazySingleton(as: ProcessControl)
class IoProcessControl implements ProcessControl {
  const IoProcessControl(this.clock);

  final Clock clock;

  Future<bool> _groupAlive(int pid) async => Platform.isWindows
      ? isAlive(pid)
      : (await Process.run('zsh', <String>[
              '-c',
              r'kill -0 -- "-$1"',
              '_',
              '$pid',
            ])).exitCode ==
            0;

  @override
  Future<void> killGroup(
    int pid, {
    Duration grace = const Duration(seconds: 5),
  }) async {
    if (Platform.isWindows) {
      await Process.run('taskkill.exe', <String>['/T', '/F', '/PID', '$pid']);
      return;
    }
    Future<void> signal(String name, ProcessSignal fallback) async {
      final ProcessResult r = await Process.run('zsh', <String>[
        '-c',
        'kill -$name -- "-\$1"',
        '_',
        '$pid',
      ]);
      if (r.exitCode != 0) {
        Process.killPid(pid, fallback);
      }
    }

    await signal('TERM', ProcessSignal.sigterm);
    final DateTime deadline = clock.now().add(grace);
    while (clock.now().isBefore(deadline)) {
      if (!await _groupAlive(pid)) {
        return;
      }
      await clock.sleep(const Duration(milliseconds: 100));
    }
    await signal('KILL', ProcessSignal.sigkill);
  }

  @override
  bool isAlive(int pid) => Platform.isWindows
      ? Process.runSync('tasklist.exe', <String>[
          '/FI',
          'PID eq $pid',
          '/NH',
          '/FO',
          'CSV',
        ]).stdout.toString().contains('"$pid"')
      : Process.runSync('kill', <String>['-0', '$pid']).exitCode == 0;

  @override
  Future<bool> nestedUsernsBlocked({String bwrap = 'bwrap'}) async {
    Future<bool> starts(List<String> inner) async {
      try {
        final ProcessResult r = await Process.run(bwrap, <String>[
          '--unshare-user',
          '--dev-bind',
          '/',
          '/',
          ...inner,
        ]);
        return r.exitCode == 0;
      } on ProcessException {
        return false;
      }
    }

    return await starts(<String>['true']) &&
        !await starts(<String>[
          'bwrap',
          '--unshare-user',
          '--dev-bind',
          '/',
          '/',
          'true',
        ]);
  }

  @override
  Future<Either<Failure, Option<int>>> userId({
    String id = 'id',
    bool? windows,
  }) async {
    if (windows ?? Platform.isWindows) {
      return const Right<Failure, Option<int>>(None());
    }
    final ProcessResult r;
    try {
      r = await Process.run(id, <String>['-u']);
    } on ProcessException catch (e) {
      return Left<Failure, Option<int>>(
        Failure.process('id -u', 127, e.message),
      );
    }
    if (r.exitCode != 0) {
      return Left<Failure, Option<int>>(
        Failure.process('id -u', r.exitCode, '${r.stderr}'),
      );
    }
    final String out = '${r.stdout}'.trim();
    final int? uid = int.tryParse(out);
    if (uid == null) {
      return Left<Failure, Option<int>>(
        Failure.parse('id -u', 'not a number: $out'),
      );
    }
    return Right<Failure, Option<int>>(Some<int>(uid));
  }
}
