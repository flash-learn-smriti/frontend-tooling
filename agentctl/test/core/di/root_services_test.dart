import 'package:agentctl/src/core/di/root_services.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

void main() {
  test('rootServices configures the container and hands out its services', () {
    final GetIt getIt = GetIt.asNewInstance();

    final RootServices services = rootServices(getIt);

    expect(identical(services.host, getIt<HostEnvironment>()), isTrue);
    expect(identical(services.files, getIt<FileStore>()), isTrue);
    expect(identical(services.clock, getIt<Clock>()), isTrue);
  });
}
