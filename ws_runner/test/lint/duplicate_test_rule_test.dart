import 'package:test/test.dart';
import 'package:ws_runner/src/lint/duplicate_test_rule.dart';

import 'support/run_rule.dart';

String sameBody(String earlier, int line) =>
    "same body as '$earlier' (line $line): no change can fail one and pass "
    'the other; delete one';

void main() {
  test('covers its id and the same-body phrase', () {
    expect(const DuplicateTestRule().id, 'smriti/duplicate-test');
    expect(const DuplicateTestRule().covers, contains('smriti/duplicate-test'));
    expect(const DuplicateTestRule().covers, contains('same body'));
  });

  test('flags a later case whose body matches an earlier one in its group', () {
    expect(
      violationMessages(
        const DuplicateTestRule(),
        'void main() {\n'
        "  group('g', () {\n"
        "    test('a', () {\n"
        '      expect(1, 1);\n'
        '    });\n'
        "    test('b', () {\n"
        '      expect(1, 1);\n'
        '    });\n'
        '  });\n'
        '}\n',
      ),
      <String>['6 ${sameBody('a', 3)}'],
    );
  });

  test('flags a testWidgets case that repeats a test body', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        "  testWidgets('b', (tester) {\n"
        '    expect(1, 1);\n'
        '  });\n'
        '}\n',
      ),
      <int>[5],
    );
  });

  test('reports each later copy against the earliest identical case', () {
    expect(
      violationMessages(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        "  test('b', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        "  test('c', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        '}\n',
      ),
      <String>['5 ${sameBody('a', 2)}', '8 ${sameBody('a', 2)}'],
    );
  });

  test('flags a copy of a body directly under main', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        "  test('b', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        '}\n',
      ),
      <int>[5],
    );
  });

  test('does not flag copies that run under different options', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  testWidgets('a', (tester) async {\n"
        '    await tester.pump();\n'
        '  }, variant: kLight);\n'
        "  testWidgets('b', (tester) async {\n"
        '    await tester.pump();\n'
        '  }, variant: kDark);\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('does not compare cases in different groups', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  group('one', () {\n"
        "    test('a', () {\n"
        '      expect(1, 1);\n'
        '    });\n'
        '  });\n'
        "  group('two', () {\n"
        "    test('b', () {\n"
        '      expect(1, 1);\n'
        '    });\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('does not compare a case in main with one in a group', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        "  group('g', () {\n"
        "    test('b', () {\n"
        '      expect(1, 1);\n'
        '    });\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('does not compare a case with one in a nested group', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  group('outer', () {\n"
        "    test('a', () {\n"
        '      expect(1, 1);\n'
        '    });\n'
        "    group('inner', () {\n"
        "      test('b', () {\n"
        '        expect(1, 1);\n'
        '      });\n'
        '    });\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('ignores whitespace and comments when comparing bodies', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1,1);\n'
        '  });\n'
        "  test('b', () {\n"
        '    // the same check\n'
        '    expect(1, 1);\n'
        '  });\n'
        '}\n',
      ),
      <int>[5],
    );
  });

  test('does not flag bodies that differ in one token', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        "  test('b', () {\n"
        '    expect(1, 2);\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('does not flag two empty bodies', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {});\n"
        "  test('b', () {});\n"
        '}\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a setUp body that matches a test body', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        '  setUp(() {\n'
        '    expect(1, 1);\n'
        '  });\n'
        "  test('b', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a file with a single case', () {
    expect(
      violationLines(
        const DuplicateTestRule(),
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1, 1);\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
