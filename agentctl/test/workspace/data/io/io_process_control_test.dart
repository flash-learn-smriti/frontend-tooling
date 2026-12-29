import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/process_group.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/posix_only.dart';

bool _exists(int pid) =>
    Process.runSync('kill', <String>['-0', '$pid']).exitCode == 0;

Future<void> _gone(int pid) async {
  for (int i = 0; i < 50 && _exists(pid); i++) {
    // lint-allow: smriti/wall-clock-wait — polls real OS processes that the kernel reaps asynchronously; there is no event to await
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

(String, List<String>) _sleeper() => Platform.isWindows
    ? ('ping', <String>['-n', '300', '127.0.0.1'])
    : ('sleep', <String>['300']);

void main() {
  const IoProcessControl control = IoProcessControl(SystemClock());

  test(
    'killGroup stops every member of a setsid process group (A10)',
    skip: posixOnly('setsid process groups and zsh children are POSIX-only'),
    () async {
      final GroupedCommand command = groupedCommand('zsh', <String>[
        '-c',
        r'sleep 300 & echo $!; sleep 300 & echo $!; wait',
      ]);
      final Process leader = await Process.start(
        command.executable,
        command.args,
      );
      addTearDown(() => Process.killPid(leader.pid, ProcessSignal.sigkill));
      final List<int> members = await leader.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .take(2)
          .map(int.parse)
          .toList();

      await control.killGroup(leader.pid, grace: const Duration(seconds: 2));

      await leader.exitCode;
      for (final int member in members) {
        await _gone(member);
        expect(_exists(member), isFalse, reason: 'member $member');
      }
      expect(control.isAlive(leader.pid), isFalse);
    },
  );

  test('killGroup stops a child that leads no group (A10)', () async {
    final (String, List<String>) sleeper = _sleeper();
    final Process child = await Process.start(sleeper.$1, sleeper.$2);
    addTearDown(() => Process.killPid(child.pid, ProcessSignal.sigkill));

    await control.killGroup(child.pid, grace: const Duration(seconds: 2));

    await child.exitCode.timeout(const Duration(seconds: 10));
    expect(control.isAlive(child.pid), isFalse);
  });

  test('isAlive is true for this process and false for an exited child '
      '(A10)', () async {
    final Process child = await Process.start(
      Platform.isWindows ? 'cmd' : 'true',
      Platform.isWindows ? <String>['/c', 'exit', '0'] : <String>[],
    );
    await child.exitCode;
    expect(control.isAlive(pid), isTrue);
    expect(control.isAlive(child.pid), isFalse);
  });

  test(
    'userId is the number id -u prints (A10)',
    skip: posixOnly('id -u is POSIX-only'),
    () async {
      final int printed = int.parse(
        (Process.runSync('id', <String>['-u']).stdout as String).trim(),
      );
      expect(
        await control.userId(),
        Either<Failure, Option<int>>.of(Some<int>(printed)),
      );
    },
  );

  test('userId is none on Windows, which has no uid', () async {
    expect(
      await control.userId(id: 'no_such_id_binary', windows: true),
      Either<Failure, Option<int>>.of(const None()),
    );
  });

  test('userId is a process Failure when id is missing', () async {
    final Either<Failure, Option<int>> r = await control.userId(
      id: 'no_such_id_binary',
      windows: false,
    );
    expect(r.isLeft(), isTrue);
    final Failure? failure = r.getLeft().toNullable();
    expect(
      failure,
      isA<ProcessFailure>().having(
        (ProcessFailure f) => f.exitCode,
        'exitCode',
        127,
      ),
    );
  });

  test(
    'userId is a parse Failure when id prints no number',
    skip: posixOnly(
      'echo is a POSIX binary; Windows has no id to stand in for',
    ),
    () async {
      final Either<Failure, Option<int>> r = await control.userId(id: 'echo');
      expect(
        r.getLeft().toNullable(),
        isA<ParseFailure>()
            .having((ParseFailure f) => f.source, 'source', 'id -u')
            .having((ParseFailure f) => f.reason, 'reason', 'not a number: -u'),
      );
    },
  );

  group(
    'nestedUsernsBlocked',
    skip: posixOnly('bwrap user namespaces are Linux-only'),
    () {
      late Directory dir;
      setUp(() => dir = Directory.systemTemp.createTempSync('bwrap_stub'));
      tearDown(() => dir.deleteSync(recursive: true));

      Future<bool> probe(String body) {
        final File stub = File('${dir.path}/bwrap')
          ..writeAsStringSync('#!/usr/bin/env zsh\n$body\n');
        Process.runSync('chmod', <String>['+x', stub.path]);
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
    },
  );

  test('the container resolves ProcessControl to an IoProcessControl '
      '(A7)', () {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    expect(
      getIt<ProcessControl>(),
      isA<IoProcessControl>().having(
        (IoProcessControl c) => c.clock,
        'clock',
        isA<SystemClock>(),
      ),
    );
  });
}
