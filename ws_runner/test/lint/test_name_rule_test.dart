import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags a name over 100 characters, written as adjacent literals', () {
    final String long = 'a' * 60;
    expect(
      violationMessages(
        TestNameRule(),
        "void main() { test('$long' '$long', () {}); }\n",
      ),
      <String>[
        '1 name is 120 characters; keep it at most 100, and move detail into the assertion',
      ],
    );
  });

  test('flags a repeated step tag', () {
    expect(
      violationMessages(
        TestNameRule(),
        "void main() { testWidgets('shows (A4) then hides (A4, A5)', (t) async {}); }\n",
      ),
      <String>['1 repeats the tag (A4); name each tag once, at the end'],
    );
  });

  test('flags a name built with replace or interpolating a constant', () {
    expect(
      violationLines(
        TestNameRule(),
        "const String kCase = 'x';\n"
        'void main() {\n'
        "  test('a b'.replaceAll('a', ''), () {});\n"
        r"  test('runs $kCase', () {});"
        '\n'
        '  test(kCase, () {});\n'
        '}\n',
      ),
      <int>[3, 4, 5],
    );
  });

  test('allows a short literal, a loop variable and adjacent literals', () {
    expect(
      violationLines(
        TestNameRule(),
        'void main() {\n'
        "  for (final c in cases) { test('runs \${c.name}', () {}); test(c.name, () {}); }\n"
        "  blocTest<A, B>('emits (A1, A2)' ' in order', build: () => a);\n"
        '}\n',
      ),
      isEmpty,
    );
  });

  test('splits tags on commas and whitespace', () {
    expect(
      violationMessages(
        TestNameRule(),
        'void main() {\n'
        "  test('a (A1 B2,C3  A1)', () {});\n"
        "  test('b (A1) (B2,\\tB2)', () {});\n"
        "  test('c (A1, B2 C3)', () {});\n"
        '}\n',
      ),
      <String>[
        '2 repeats the tag (A1); name each tag once, at the end',
        '3 repeats the tag (B2); name each tag once, at the end',
      ],
    );
  });
}
