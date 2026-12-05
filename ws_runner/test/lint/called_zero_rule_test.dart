import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags called(0) and a conditional count with a zero branch', () {
    expect(
      violationLines(
        CalledZeroRule(),
        'void f() {\n'
        '  verify(() => m.a()).called(0);\n'
        '  verify(() => m.b()).called(on ? 1 : 0);\n'
        '}\n',
      ),
      <int>[2, 3],
    );
  });

  test('allows non-zero counts and verifyNever', () {
    expect(
      violationLines(
        CalledZeroRule(),
        'void f() {\n'
        '  verify(() => m.a()).called(1);\n'
        '  verifyNever(() => m.b());\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
