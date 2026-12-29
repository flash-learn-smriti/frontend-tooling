import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags a non-zero Future.delayed and sleep', () {
    expect(
      violationLines(
        const WallClockWaitRule(),
        'Future<void> f() async {\n'
        '  await Future.delayed(const Duration(milliseconds: 5));\n'
        '  await Future<void>.delayed(d);\n'
        '  sleep(const Duration(seconds: 1));\n'
        '}\n',
      ),
      <int>[2, 3, 4],
    );
  });

  test('allows a zero delay', () {
    expect(
      violationLines(
        const WallClockWaitRule(),
        'Future<void> f() async {\n'
        '  await Future.delayed(Duration.zero);\n'
        '  await Future<void>.delayed(const Duration());\n'
        '  await Future<void>.delayed(Duration(seconds: 0));\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('does not apply to integration_test/', () {
    expect(
      const WallClockWaitRule().appliesTo(
        'apps/smriti/integration_test/f.dart',
      ),
      isFalse,
    );
  });
}
