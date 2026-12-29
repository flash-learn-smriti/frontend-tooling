import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/core/di/agent_runner_module.dart';
import 'package:agentctl/src/core/di/injection.config.dart';
import 'package:agentctl/src/core/di/run_providers.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

final Expando<bool> _configured = Expando<bool>('configured GetIt');

// ponytail: allowMultipleRegistrations turns the generator's duplicate check
// off for the whole container, so a doubly registered type goes unnoticed.
@InjectableInit(allowMultipleRegistrations: true)
GetIt configureDependencies(GetIt getIt) {
  if (_configured[getIt] ?? false) {
    return getIt;
  }
  _configured[getIt] = true;
  getIt.init();
  registerRunProviders(getIt);
  return getIt..registerLazySingleton<AgentRunnerFor>(
    () => agentRunnerFactory(getIt<Clock>(), getIt<FileStore>()),
  );
}
