import 'dart:io';

import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

import '../../core/failure.dart';
import '../domain/clock.dart';
import '../domain/process_control.dart';

@LazySingleton(as: ProcessControl)
class IoProcessControl implements ProcessControl {
  const IoProcessControl(this.clock);

  final Clock clock;

  Future<bool> _groupAlive(int pid) async =>
      (await Process.run('bash', [
        '-c',
        'kill -0 -- "-\$1"',
        '_',
        '$pid',
      ])).exitCode ==
      0;

  @override
  Future<void> killGroup(
    int pid, {
    Duration grace = const Duration(seconds: 5),
  }) async {
    Future<void> signal(String name, ProcessSignal fallback) async {
      final r = await Process.run('bash', [
        '-c',
        'kill -$name -- "-\$1"',
        '_',
        '$pid',
      ]);
      // No such group: the child never led one.
      if (r.exitCode != 0) Process.killPid(pid, fallback);
    }

    await signal('TERM', ProcessSignal.sigterm);
    final deadline = clock.now().add(grace);
    while (clock.now().isBefore(deadline)) {
      if (!await _groupAlive(pid)) return;
      await clock.sleep(const Duration(milliseconds: 100));
    }
    await signal('KILL', ProcessSignal.sigkill);
  }

  @override
  bool isAlive(int pid) =>
      Process.runSync('kill', ['-0', '$pid']).exitCode == 0;

  @override
  Future<bool> nestedUsernsBlocked({String bwrap = 'bwrap'}) async {
    Future<bool> starts(List<String> inner) async {
      try {
        final r = await Process.run(bwrap, [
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

    return await starts(['true']) &&
        !await starts([
          'bwrap',
          '--unshare-user',
          '--dev-bind',
          '/',
          '/',
          'true',
        ]);
  }

  @override
  Future<Either<Failure, int>> userId({String id = 'id'}) async {
    final ProcessResult r;
    try {
      r = await Process.run(id, ['-u']);
    } on ProcessException catch (e) {
      return Left(Failure.process('id -u', 127, e.message));
    }
    if (r.exitCode != 0) {
      return Left(Failure.process('id -u', r.exitCode, '${r.stderr}'));
    }
    final out = '${r.stdout}'.trim();
    final uid = int.tryParse(out);
    if (uid == null) return Left(Failure.parse('id -u', 'not a number: $out'));
    return Right(uid);
  }
}
