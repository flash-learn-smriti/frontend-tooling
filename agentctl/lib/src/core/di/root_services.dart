import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:get_it/get_it.dart';

typedef RootServices = ({HostEnvironment host, FileStore files, Clock clock});

RootServices rootServices(GetIt getIt) {
  configureDependencies(getIt);
  return (
    host: getIt<HostEnvironment>(),
    files: getIt<FileStore>(),
    clock: getIt<Clock>(),
  );
}
