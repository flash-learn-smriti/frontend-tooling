import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io_process_control.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

bool _exists(int pid) => Process.runSync('kill', ['-0', '$pid']).exitCode == 0;

Future<void> _gone(int pid) async {
  for (var i = 0; i < 50 && _exists(pid); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

void main() {
  const control = IoProcessControl(SystemClock());

  test(
    'killGroup stops every member of a setsid process group (A10)',
    () async {
      final leader = await Process.start('setsid', [
        'bash',
        '-c',
        'sleep 300 & echo \$!; sleep 300 & echo \$!; wait',
      ]);
      addTearDown(() => Process.killPid(leader.pid, ProcessSignal.sigkill));
      final members = await leader.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .take(2)
          .map(int.parse)
          .toList();

      await control.killGroup(leader.pid, grace: const Duration(seconds: 2));

      await leader.exitCode;
      for (final member in members) {
        await _gone(member);
        expect(_exists(member), isFalse, reason: 'member $member');
      }
      expect(control.isAlive(leader.pid), isFalse);
    },
  );

  test('killGroup stops a child that leads no group (A10)', () async {
    final child = await Process.start('sleep', ['300']);
    addTearDown(() => Process.killPid(child.pid, ProcessSignal.sigkill));

    await control.killGroup(child.pid, grace: const Duration(seconds: 2));

    await child.exitCode.timeout(const Duration(seconds: 10));
    expect(control.isAlive(child.pid), isFalse);
  });

  test('isAlive is true for this process and false for an exited child '
      '(A10)', () async {
    final child = await Process.start('true', []);
    await child.exitCode;
    expect(control.isAlive(pid), isTrue);
    expect(control.isAlive(child.pid), isFalse);
  });

  test('userId is the number id -u prints (A10)', () async {
    final printed = int.parse(
      (Process.runSync('id', ['-u']).stdout as String).trim(),
    );
    expect(await control.userId(), Either<Object, int>.of(printed));
  });

  test('userId is a process Failure when id is missing', () async {
    final r = await control.userId(id: 'no_such_id_binary');
    expect(r.isLeft(), isTrue);
    final failure = r.getLeft().toNullable();
    expect(failure, isA<ProcessFailure>());
    expect((failure! as ProcessFailure).exitCode, 127);
  });

  test('userId is a parse Failure when id prints no number', () async {
    final r = await control.userId(id: 'echo');
    expect(r.getLeft().toNullable(), isA<ParseFailure>());
  });

  group('nestedUsernsBlocked', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('bwrap_stub'));
    tearDown(() => dir.deleteSync(recursive: true));

    // The outer call has 5 arguments; the nested one carries more.
    Future<bool> probe(String body) {
      final stub = File('${dir.path}/bwrap')
        ..writeAsStringSync('#!/bin/sh\n$body\n');
      Process.runSync('chmod', ['+x', stub.path]);
      return control.nestedUsernsBlocked(bwrap: stub.path);
    }

    test(
      'is true when the outer bwrap starts and the nested one fails',
      () async {
        expect(await probe(r'[ "$#" -le 5 ]'), isTrue);
      },
    );

    test('is false when both bwrap calls start', () async {
      expect(await probe('exit 0'), isFalse);
    });

    test('is false when the outer bwrap fails', () async {
      expect(await probe('exit 1'), isFalse);
    });

    test('is false when bwrap is missing', () async {
      expect(
        await control.nestedUsernsBlocked(bwrap: '${dir.path}/absent'),
        isFalse,
      );
    });
  });

  test('the container resolves ProcessControl to an IoProcessControl '
      '(A7)', () {
    final getIt = configureDependencies(GetIt.asNewInstance());
    expect(getIt<ProcessControl>(), isA<IoProcessControl>());
  });
}
