import 'package:agentctl/src/core/di/injection.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

void main() {
  test('configureDependencies returns the GetIt it was given (A4)', () {
    final GetIt getIt = GetIt.asNewInstance();
    expect(identical(configureDependencies(getIt), getIt), isTrue);
  });

  test('a second configureDependencies on the same GetIt is a no-op and does '
      'not throw (A4)', () {
    final GetIt getIt = GetIt.asNewInstance();
    configureDependencies(getIt);
    expect(identical(configureDependencies(getIt), getIt), isTrue);
  });
}
