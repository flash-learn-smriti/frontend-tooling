import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

void main() {
  test('IoHostEnvironment answers a variable the process has, and null for one '
      'it lacks (A6)', () {
    const IoHostEnvironment host = IoHostEnvironment();
    expect(host['PATH'], Platform.environment['PATH']);
    expect(host['AGENTCTL_LEGACY_UNSET_KEY'], isNull);
  });

  test('IoHostEnvironment.all is the process environment (A6)', () {
    expect(const IoHostEnvironment().all, Platform.environment);
  });

  test('MapHostEnvironment answers from its map, and all is the map (A6)', () {
    const MapHostEnvironment host = MapHostEnvironment(<String, String>{
      'A': '1',
    });
    expect(host['A'], '1');
    expect(host['B'], isNull);
    expect(host.all, <String, String>{'A': '1'});
  });

  test('configureDependencies resolves HostEnvironment to an '
      'IoHostEnvironment (A6)', () {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    expect(
      getIt<HostEnvironment>(),
      isA<IoHostEnvironment>().having(
        (IoHostEnvironment host) => host.all,
        'all',
        Platform.environment,
      ),
    );
  });
}
