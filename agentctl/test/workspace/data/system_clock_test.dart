import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

void main() {
  test(
    'SystemClock.now lies between two DateTime.now reads around it (A9)',
    () {
      final before = DateTime.now();
      final read = const SystemClock().now();
      final after = DateTime.now();
      expect(read.isBefore(before), isFalse);
      expect(read.isAfter(after), isFalse);
    },
  );

  test('SystemClock.sleep waits at least the given duration (A9)', () async {
    const wait = Duration(milliseconds: 50);
    final watch = Stopwatch()..start();
    await const SystemClock().sleep(wait);
    expect(watch.elapsed, greaterThanOrEqualTo(wait));
  });

  test('the container resolves Clock to a SystemClock (A7)', () {
    final getIt = configureDependencies(GetIt.asNewInstance());
    expect(getIt<Clock>(), isA<SystemClock>());
  });
}
