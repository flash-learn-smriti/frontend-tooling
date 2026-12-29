import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

String _cites(String inner) =>
    'case name cites ($inner); specs are deleted once a feature lands: '
    "name the behaviour, and record the acceptance example in the step's covers:";

void main() {
  test('flags a name over 100 characters, written as adjacent literals', () {
    final String long = 'a' * 60;
    expect(
      violationMessages(
        const TestNameRule(),
        "void main() { test('$long' '$long', () {}); }\n",
      ),
      <String>[
        '1 name is 120 characters; keep it at most 100, and move detail into the assertion',
      ],
    );
  });

  test('reports the first tag group of a name', () {
    expect(
      violationMessages(
        const TestNameRule(),
        "void main() { testWidgets('shows (A4) then hides (A4, A5)', (t) async {}); }\n",
      ),
      <String>['1 ${_cites('A4')}'],
    );
  });

  test('flags a name built with replace or interpolating a constant', () {
    expect(
      violationLines(
        const TestNameRule(),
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
        const TestNameRule(),
        'void main() {\n'
        "  for (final c in cases) { test('runs \${c.name}', () {}); test(c.name, () {}); }\n"
        "  blocTest<A, B>('emits loaded' ' in order', build: () => a);\n"
        '}\n',
      ),
      isEmpty,
    );
  });

  test('splits tags on commas and whitespace', () {
    expect(
      violationMessages(
        const TestNameRule(),
        'void main() {\n'
        "  test('a (A1 B2,C3  A1)', () {});\n"
        "  test('b (A1) (B2,\\tB2)', () {});\n"
        "  test('c (A1, B2 C3)', () {});\n"
        '}\n',
      ),
      <String>[
        '2 ${_cites('A1 B2,C3  A1')}',
        '3 ${_cites('A1')}',
        '4 ${_cites('A1, B2 C3')}',
      ],
    );
  });

  group('spec tags', () {
    test('flags a single acceptance tag', () {
      expect(
        violationMessages(
          const TestNameRule(),
          "void main() {\n  test('loads the deck (A3)', () {});\n}\n",
        ),
        <String>['2 ${_cites('A3')}'],
      );
    });

    test('flags a tag list', () {
      expect(
        violationMessages(
          const TestNameRule(),
          "void main() {\n  testWidgets('shows cards (A3, A4)', (t) async {});\n}\n",
        ),
        <String>['2 ${_cites('A3, A4')}'],
      );
    });

    test('flags a decision tag in a blocTest', () {
      expect(
        violationMessages(
          const TestNameRule(),
          'void main() {\n'
          "  blocTest<B, S>('emits loaded (D2)', build: () => b);\n"
          '}\n',
        ),
        <String>['2 ${_cites('D2')}'],
      );
    });

    test('passes a parenthesis that is not a tag', () {
      expect(
        violationMessages(
          const TestNameRule(),
          "void main() {\n  test('pads the page (A4 paper)', () {});\n}\n",
        ),
        isEmpty,
      );
      expect(
        violationMessages(
          const TestNameRule(),
          "void main() {\n  test('shows A4 paper size', () {});\n}\n",
        ),
        isEmpty,
      );
    });

    test('reports one violation per name', () {
      expect(
        violationMessages(
          const TestNameRule(),
          "void main() {\n  test('a (A1) and (A2)', () {});\n}\n",
        ),
        <String>['2 ${_cites('A1')}'],
      );
    });
  });
}
