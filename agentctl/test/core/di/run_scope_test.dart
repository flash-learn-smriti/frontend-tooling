import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

void main() {
  late Directory dir;
  late RecordingShell shell;
  late Workspace ws;
  late GetIt getIt;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('run_scope_test');
    shell = RecordingShell();
    ws = Workspace(dir.path, shell, files: const IoFileStore());
    getIt = GetIt.asNewInstance();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('lenientRetry falls back to a default retry when the strict one '
      'throws a GateError (Q1)', () {
    final InfraRetry strict = InfraRetry(
      clock: const SystemClock(),
      budget: const Duration(minutes: 5),
    );
    expect(
      lenientRetry(() => strict, clock: const SystemClock())(),
      same(strict),
    );

    final InfraRetry fallback = lenientRetry(
      () => throw GateError('budgets is not a map'),
      clock: const SystemClock(),
    )();
    expect(fallback.budget, const Duration(minutes: 30));
  });

  test('pushRunScope registers the workspace, its shell and a lazily built '
      'retry (A7)', () {
    int built = 0;
    final InfraRetry retry = InfraRetry(clock: const SystemClock());
    pushRunScope(
      getIt,
      ws: ws,
      retry: () {
        built++;
        return retry;
      },
    );

    expect(getIt<Workspace>(), same(ws));
    expect(getIt<Shell>(), same(shell));
    expect(built, 0);
    expect(getIt<InfraRetry>(), same(retry));
    expect(built, 1);
  });

  test('pushRunScope registers paths and a ledger only when they are given '
      '(A7)', () async {
    pushRunScope(
      getIt,
      ws: ws,
      retry: () => InfraRetry(clock: const SystemClock()),
    );
    expect(getIt.isRegistered<StatePaths>(), isFalse);
    expect(getIt.isRegistered<Ledger>(), isFalse);
    await getIt.popScope();

    final StatePaths paths = StatePaths(dir.path, files: const IoFileStore());
    final Ledger ledger = Ledger(
      '${dir.path}/l.jsonl',
      files: const IoFileStore(),
      clock: const SystemClock(),
    );
    pushRunScope(
      getIt,
      ws: ws,
      retry: () => InfraRetry(clock: const SystemClock()),
      paths: paths,
      ledger: ledger,
    );
    expect(getIt<StatePaths>(), same(paths));
    expect(getIt<Ledger>(), same(ledger));
  });

  test('the ledger resolved twice is the instance the scope holds (A7)', () {
    final Ledger ledger = Ledger(
      '${dir.path}/l.jsonl',
      files: const IoFileStore(),
      clock: const SystemClock(),
    );
    pushRunScope(
      getIt,
      ws: ws,
      retry: () => InfraRetry(clock: const SystemClock()),
      ledger: ledger,
    );

    expect(getIt<Ledger>(), same(ledger));
    expect(getIt<Ledger>(), same(getIt<Ledger>()));
  });

  test('popScope removes every run value (A7)', () async {
    pushRunScope(
      getIt,
      ws: ws,
      retry: () => InfraRetry(clock: const SystemClock()),
      paths: StatePaths(dir.path, files: const IoFileStore()),
      ledger: Ledger(
        '${dir.path}/l.jsonl',
        files: const IoFileStore(),
        clock: const SystemClock(),
      ),
    );
    await getIt.popScope();

    expect(getIt.isRegistered<Workspace>(), isFalse);
    expect(getIt.isRegistered<Shell>(), isFalse);
    expect(getIt.isRegistered<InfraRetry>(), isFalse);
    expect(getIt.isRegistered<StatePaths>(), isFalse);
    expect(getIt.isRegistered<Ledger>(), isFalse);
  });

  test(
    'a second run scope shadows the first until it is popped (A7)',
    () async {
      final Workspace other = Workspace(
        '${dir.path}/other',
        RecordingShell(),
        files: const IoFileStore(),
      );
      pushRunScope(
        getIt,
        ws: ws,
        retry: () => InfraRetry(clock: const SystemClock()),
      );
      expect(getIt<Workspace>(), same(ws));

      await getIt.popScope();
      pushRunScope(
        getIt,
        ws: other,
        retry: () => InfraRetry(clock: const SystemClock()),
      );
      expect(getIt<Workspace>(), same(other));
    },
  );

  test('withRunScope returns only after the scope is disposed', () async {
    bool disposed = false;
    final int result = await withRunScope(
      getIt,
      ws: ws,
      retry: () => InfraRetry(clock: const SystemClock()),
      body: () async {
        getIt.registerSingleton<String>(
          'held',
          dispose: (_) async {
            await Future<void>.value();
            disposed = true;
          },
        );
        return 7;
      },
    );

    expect(result, 7);
    expect(disposed, isTrue);
    expect(getIt.isRegistered<Workspace>(), isFalse);
  });
}
