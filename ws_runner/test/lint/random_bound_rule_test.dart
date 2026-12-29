import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags a draw in a for, while and do-while condition', () {
    expect(
      violationLines(
        const RandomBoundRule(),
        'void f(Random r) {\n'
        '  for (int i = 0; i < r.nextInt(5); i++) {}\n'
        '  while (r.nextBool()) {}\n'
        '  do {} while (r.nextDouble() < 0.5);\n'
        '}\n',
      ),
      <int>[2, 3, 4],
    );
  });

  test('flags unseeded Random() and Random.secure()', () {
    expect(
      violationLines(
        const RandomBoundRule(),
        'final kA = Random();\nfinal kB = Random.secure();\n',
      ),
      <int>[1, 2],
    );
  });

  test('allows a seeded Random and a bound drawn before the loop', () {
    expect(
      violationLines(
        const RandomBoundRule(),
        'void f() {\n'
        '  final Random r = Random(42);\n'
        '  final int n = r.nextInt(5);\n'
        '  for (int i = 0; i < n; i++) { r.nextInt(3); }\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
