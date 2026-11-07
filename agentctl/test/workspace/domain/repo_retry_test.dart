import 'dart:io';

import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/function_clock.dart';
import '../../support/recording_shell.dart';

void main() {
  late Directory dir;
  late RecordingShell shell;
  late Repo repo;
  late List<Duration> slept;
  late DateTime clock;
  const offline = ProcResult(
    128,
    '',
    "fatal: unable to access 'https://github.com/x/y.git/': "
        'Could not resolve host: github.com',
  );

  bool git(List<String> a, String verb) => a.contains(verb);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_repo_');
    shell = RecordingShell();
    clock = DateTime.utc(2026, 10, 4);
    slept = [];
    final ws = Workspace(dir.path, shell, files: const IoFileStore());
    repo = Repo(
      ws,
      environment: const {},
      git: GitRepository(
        ws,
        InfraRetry(
          clock: FunctionClock(() => clock, (d) async {
            slept.add(d);
            clock = clock.add(d);
          }),
        ),
      ),
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('fetch', () {
    test('retries an outage and then succeeds', () async {
      shell.onEach((e, a) => git(a, 'fetch'), [
        offline,
        const ProcResult(0, '', ''),
      ]);
      await repo.fetch();
      expect(shell.calls, hasLength(2));
      expect(slept, [const Duration(seconds: 5)]);
    });

    test('a failure that is not the network is thrown at once', () async {
      shell.on(
        (e, a) => git(a, 'fetch'),
        const ProcResult(
          128,
          '',
          "fatal: 'origin' does not appear to be a git repository",
        ),
      );
      await expectLater(
        repo.fetch(),
        throwsA(
          isA<GateError>().having(
            (e) => e,
            'plain',
            isNot(isA<InfraFailure>()),
          ),
        ),
      );
      expect(shell.calls, hasLength(1));
    });

    test('an outage that lasts is an InfraFailure', () async {
      shell.on((e, a) => git(a, 'fetch'), offline);
      await expectLater(repo.fetch(), throwsA(isA<InfraFailure>()));
      expect(
        slept.fold(Duration.zero, (a, b) => a + b),
        const Duration(minutes: 30),
      );
    });
  });

  group('push', () {
    test('retries an outage and then succeeds', () async {
      shell.onEach((e, a) => git(a, 'push'), [
        offline,
        offline,
        const ProcResult(0, '', ''),
      ]);
      await repo.push('feat-t--01');
      expect(shell.calls, hasLength(3));
      expect(slept, [const Duration(seconds: 5), const Duration(seconds: 15)]);
      expect(
        shell.calls.last.$2,
        containsAllInOrder([
          'push',
          '-u',
          'origin',
          'HEAD:refs/heads/feat-t--01',
        ]),
      );
    });

    test('a rejected push is fatal at once and is never retried', () async {
      shell.on(
        (e, a) => git(a, 'push'),
        const ProcResult(
          1,
          '',
          '! [rejected] HEAD -> feat-t (non-fast-forward)',
        ),
      );
      await expectLater(
        repo.push('feat-t'),
        throwsA(
          isA<GateError>()
              .having((e) => e.message, 'message', contains('rejected'))
              .having((e) => e, 'plain', isNot(isA<InfraFailure>())),
        ),
      );
      expect(shell.calls, hasLength(1));
      expect(slept, isEmpty);
    });

    test('a refused credential is fatal at once', () async {
      shell.on(
        (e, a) => git(a, 'push'),
        const ProcResult(
          128,
          '',
          'git@github.com: Permission denied (publickey).',
        ),
      );
      await expectLater(repo.push('feat-t'), throwsA(isA<GateError>()));
      expect(shell.calls, hasLength(1));
    });

    test(
      'an outage that lasts is an InfraFailure, not a silent false',
      () async {
        shell.on((e, a) => git(a, 'push'), offline);
        await expectLater(repo.push('feat-t'), throwsA(isA<InfraFailure>()));
      },
    );

    test('a forced push keeps its lease through a retry', () async {
      shell.onEach((e, a) => git(a, 'push'), [
        offline,
        const ProcResult(0, '', ''),
      ]);
      await repo.push('feat-t', force: true);
      expect(
        shell.calls
            .map((c) => c.$2)
            .every((a) => a.contains('--force-with-lease')),
        isTrue,
      );
    });
  });
}
