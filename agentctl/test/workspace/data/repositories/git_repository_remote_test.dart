import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/function_clock.dart';
import '../../../support/recording_shell.dart';

void main() {
  late Directory dir;
  late RecordingShell shell;
  late GitRepository repo;
  late List<Duration> slept;
  late DateTime clock;
  const offline = ProcResult(
    128,
    '',
    "fatal: unable to access 'https://github.com/x/y.git/': "
        'Could not resolve host: github.com',
  );

  bool verb(List<String> a, String v) => a.contains(v);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('git_repository_remote_');
    shell = RecordingShell();
    clock = DateTime.utc(2026, 10, 4);
    slept = [];
    repo = GitRepository(
      Workspace(dir.path, shell, files: const IoFileStore()),
      InfraRetry(
        clock: FunctionClock(() => clock, (d) async {
          slept.add(d);
          clock = clock.add(d);
        }),
      ),
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Failure left<T>(Either<Failure, T> e) =>
      e.match((l) => l, (r) => fail('expected Left, got Right: $r'));

  test('fetch retries an outage after 5s and then succeeds (A2)', () async {
    shell.onEach((e, a) => verb(a, 'fetch'), [
      offline,
      const ProcResult(0, '', ''),
    ]);
    final r = await repo.fetch();
    expect(r.isRight(), isTrue);
    expect(shell.calls, hasLength(2));
    expect(slept, [const Duration(seconds: 5)]);
  });

  test('fetch returns Failure.infra naming git fetch once the budget is '
      'spent (A2)', () async {
    shell.on((e, a) => verb(a, 'fetch'), offline);
    final f = left(await repo.fetch());
    expect(f, isA<RetriesExhausted>());
    expect(f.message, startsWith('git fetch: still failing after retries: '));
  });

  test('push of a rejected branch returns Failure.gate '
      "'push to <branch> rejected' without a retry", () async {
    shell.on(
      (e, a) => verb(a, 'push'),
      const ProcResult(1, '', '! [rejected] HEAD -> feat-t (non-fast-forward)'),
    );
    final f = left(await repo.push('feat-t'));
    expect(f, isA<GateFailure>());
    expect(f.message, startsWith('push to feat-t rejected: '));
    expect(f.transient, isFalse);
    expect(shell.calls, hasLength(1));
    expect(slept, isEmpty);
  });

  test('push with force sends --force-with-lease on every attempt', () async {
    shell.onEach((e, a) => verb(a, 'push'), [
      offline,
      const ProcResult(0, '', ''),
    ]);
    final r = await repo.push('feat-t', force: true);
    expect(r.isRight(), isTrue);
    expect(shell.calls, hasLength(2));
    expect(
      shell.calls
          .map((c) => c.$2)
          .every((a) => a.contains('--force-with-lease')),
      isTrue,
    );
  });

  test('a git failure that is no outage returns a non-transient '
      'Failure.gate after one call', () async {
    shell.on(
      (e, a) => verb(a, 'fetch'),
      const ProcResult(
        128,
        '',
        "fatal: 'origin' does not appear to be a git repository",
      ),
    );
    final f = left(await repo.fetch());
    expect(f, isA<GateFailure>());
    expect(f.transient, isFalse);
    expect(shell.calls, hasLength(1));
  });

  test('the container resolves GitRepositoryInterface to a GitRepository in '
      'a run scope (A7)', () {
    final getIt = GetIt.asNewInstance();
    configureDependencies(getIt);
    pushRunScope(
      getIt,
      ws: Workspace(dir.path, shell, files: const IoFileStore()),
      retry: () => InfraRetry(clock: const SystemClock()),
    );
    expect(getIt<GitRepositoryInterface>(), isA<GitRepository>());
  });
}
