import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags called(0) and a conditional count with a zero branch', () {
    expect(
      violationLines(
        const CalledZeroRule(),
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
        const CalledZeroRule(),
        'void f() {\n'
        '  verify(() => m.a()).called(1);\n'
        '  verifyNever(() => m.b());\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('flags zero behind parentheses and in either conditional branch', () {
    expect(
      violationLines(
        const CalledZeroRule(),
        'void f() {\n'
        '  verify(() => m.a()).called((0));\n'
        '  verify(() => m.b()).called(on ? 0 : 1);\n'
        '  verify(() => m.c()).called(on ? (0) : 1);\n'
        '}\n',
      ),
      <int>[2, 3, 4],
    );
  });

  test('allows counts that are not a literal zero', () {
    expect(
      violationLines(
        const CalledZeroRule(),
        'void f() {\n'
        '  verify(() => m.a()).called(2);\n'
        '  verify(() => m.b()).called(on ? 2 : 3);\n'
        '  verify(() => m.c()).called(count);\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('ignores a bare called(0) and other methods', () {
    expect(
      violationLines(
        const CalledZeroRule(),
        'void f() {\n'
        '  called(0);\n'
        '  verify(() => m.a()).count(0);\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('reports the exact message at the called name', () {
    expect(
      violationMessages(
        const CalledZeroRule(),
        'void f() {\n'
        '  verify(() => m.a()).called(0);\n'
        '}\n',
      ),
      <String>[
        '2 called(0) passes a call that never matched; use verifyNever, and split a conditional count into two tests',
      ],
    );
  });
}
