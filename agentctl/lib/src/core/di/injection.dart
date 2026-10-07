import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

import 'injection.config.dart';

final _configured = Expando<bool>('configured GetIt');

@InjectableInit()
GetIt configureDependencies(GetIt getIt) {
  if (_configured[getIt] ?? false) return getIt;
  _configured[getIt] = true;
  return getIt.init();
}
