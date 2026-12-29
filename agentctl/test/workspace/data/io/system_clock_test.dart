import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

void main() {
  test(
    'SystemClock.now lies between two DateTime.now reads around it (A9)',
    () {
      final DateTime before = DateTime.now();
      final DateTime read = const SystemClock().now();
      final DateTime after = DateTime.now();
      // lint-allow: smriti/vacuous-asserts — SystemClock reads the wall clock directly and takes no injected clock
      expect(read.isBefore(before), isFalse);
      // lint-allow: smriti/vacuous-asserts — SystemClock reads the wall clock directly and takes no injected clock
      expect(read.isAfter(after), isFalse);
    },
  );

  test('SystemClock.sleep waits at least the given duration (A9)', () async {
    const Duration wait = Duration(milliseconds: 50);
    final Stopwatch watch = Stopwatch()..start();
    await const SystemClock().sleep(wait);
    expect(watch.elapsed, greaterThanOrEqualTo(wait));
  });

  test('the container resolves Clock to a SystemClock (A7)', () {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    expect(getIt<Clock>(), equals(const SystemClock()));
  });
}
