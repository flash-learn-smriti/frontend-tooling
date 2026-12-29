import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/di/injection.config.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';

// quality-ignore: parameter-count — withRunScope registers the workspace, retry factory, state paths and ledger into one scope, each required or optional on its own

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
  if (paths != null) {
    getIt.registerSingleton<StatePaths>(paths);
  }
  if (ledger != null) {
    getIt.registerSingleton<Ledger>(ledger);
  }
}

Future<T> withRunScope<T>(
  GetIt getIt, {
  required Workspace ws,
  required InfraRetry Function() retry,
  required Future<T> Function() body,
  StatePaths? paths,
  Ledger? ledger,
}) async {
  pushRunScope(getIt, ws: ws, retry: retry, paths: paths, ledger: ledger);
  try {
    return await body();
  } finally {
    await getIt.popScope();
  }
}
