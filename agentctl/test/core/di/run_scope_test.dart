import 'dart:io';

import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';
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
    ws = Workspace(dir.path, shell);
    getIt = GetIt.asNewInstance();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('lenientRetry falls back to a default retry when the strict one '
      'throws a GateError (Q1)', () {
    final strict = InfraRetry(budget: const Duration(minutes: 5));
    expect(lenientRetry(() => strict)(), same(strict));

    final fallback = lenientRetry(
      () => throw GateError('budgets is not a map'),
    )();
    expect(fallback.budget, const Duration(minutes: 30));
  });

  test('pushRunScope registers the workspace, its shell and a lazily built '
      'retry (A7)', () {
    var built = 0;
    final retry = InfraRetry();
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
    pushRunScope(getIt, ws: ws, retry: InfraRetry.new);
    expect(getIt.isRegistered<StatePaths>(), isFalse);
    expect(getIt.isRegistered<Ledger>(), isFalse);
    await getIt.popScope();

    final paths = StatePaths(dir.path);
    final ledger = Ledger('${dir.path}/l.jsonl');
    pushRunScope(
      getIt,
      ws: ws,
      retry: InfraRetry.new,
      paths: paths,
      ledger: ledger,
    );
    expect(getIt<StatePaths>(), same(paths));
    expect(getIt<Ledger>(), same(ledger));
  });

  test('the ledger resolved twice is the instance the scope holds (A7)', () {
    final ledger = Ledger('${dir.path}/l.jsonl');
    pushRunScope(getIt, ws: ws, retry: InfraRetry.new, ledger: ledger);

    expect(getIt<Ledger>(), same(ledger));
    expect(getIt<Ledger>(), same(getIt<Ledger>()));
  });

  test('popScope removes every run value (A7)', () async {
    pushRunScope(
      getIt,
      ws: ws,
      retry: InfraRetry.new,
      paths: StatePaths(dir.path),
      ledger: Ledger('${dir.path}/l.jsonl'),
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
      final other = Workspace('${dir.path}/other', RecordingShell());
      pushRunScope(getIt, ws: ws, retry: InfraRetry.new);
      expect(getIt<Workspace>(), same(ws));

      await getIt.popScope();
      pushRunScope(getIt, ws: other, retry: InfraRetry.new);
      expect(getIt<Workspace>(), same(other));
    },
  );

  test('withRunScope returns only after the scope is disposed', () async {
    var disposed = false;
    final result = await withRunScope(
      getIt,
      ws: ws,
      retry: InfraRetry.new,
      body: () async {
        getIt.registerSingleton<String>(
          'held',
          dispose: (_) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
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
