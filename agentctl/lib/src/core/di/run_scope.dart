import 'package:get_it/get_it.dart';

import '../../chain/domain/ledger.dart';
import '../../chain/domain/state_paths.dart';
import '../../workspace/domain/clock.dart';
import '../../workspace/domain/retry.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/workspace.dart';
import '../result.dart';
import 'injection.config.dart';

/// The container's retry: [strict] when it builds, a default [InfraRetry]
/// when it throws a [GateError] (a bad `budgets:`), so a git-only gate never
/// fails on a block only GitHub commands need.
InfraRetry Function() lenientRetry(
  InfraRetry Function() strict, {
  required Clock clock,
  void Function(String)? log,
}) => () {
  try {
    return strict();
  } on GateError {
    return InfraRetry(clock: clock, log: log);
  }
};

void pushRunScope(
  GetIt getIt, {
  required Workspace ws,
  required InfraRetry Function() retry,
  StatePaths? paths,
  Ledger? ledger,
}) {
  getIt
    ..enableRegisteringMultipleInstancesOfOneType()
    ..initRunScope()
    ..registerSingleton<Workspace>(ws)
    ..registerSingleton<Shell>(ws.shell)
    ..registerLazySingleton<InfraRetry>(retry);
  if (paths != null) getIt.registerSingleton<StatePaths>(paths);
  if (ledger != null) getIt.registerSingleton<Ledger>(ledger);
}

/// Runs [body] inside a run scope and waits for the scope to be disposed
/// before returning, so an enclosing scope can be popped right after.
Future<T> withRunScope<T>(
  GetIt getIt, {
  required Workspace ws,
  required InfraRetry Function() retry,
  StatePaths? paths,
  Ledger? ledger,
  required Future<T> Function() body,
}) async {
  pushRunScope(getIt, ws: ws, retry: retry, paths: paths, ledger: ledger);
  try {
    return await body();
  } finally {
    await getIt.popScope();
  }
}
