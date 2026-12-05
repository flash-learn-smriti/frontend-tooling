import 'package:agentctl/src/core/di/injection.config.dart';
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
  return getIt.init();
}
