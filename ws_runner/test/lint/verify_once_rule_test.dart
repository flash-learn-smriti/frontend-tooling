import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags a call verified twice with the same arguments', () {
    expect(
      violationLines(
        VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(1)).called(1);\n'
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      <int>[4],
    );
  });

  test(
    'flags a verify after verifyInOrder when either side uses only any()',
    () {
      expect(
        violationLines(
          VerifyOnceRule(),
          'void main() {\n'
          '  test("a", () {\n'
          '    verifyInOrder(<void Function()>[() => m.save(1), () => m.load()]);\n'
          '    verify(() => m.save(any())).called(1);\n'
          '  });\n'
          '}\n',
        ),
        <int>[4],
      );
    },
  );

  test('allows distinct arguments, separate tests, and a reset in between', () {
    expect(
      violationLines(
        VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(1)).called(1);\n'
        '    verify(() => m.save(2)).called(1);\n'
        '    verify(() => other.save(1)).called(1);\n'
        '  });\n'
        '  test("b", () {\n'
        '    verify(() => m.save(1)).called(1);\n'
        '    clearInteractions(m);\n'
        '    verify(() => m.save(1)).called(1);\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('flags each repeat in event order across differing arguments', () {
    expect(
      violationLines(
        VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(1));\n'
        '    verify(() => m.save(2));\n'
        '    verify(() => m.save(1));\n'
        '    verify(() => m.save(2));\n'
        '    verify(() => m.save(any()));\n'
        '    verify(() => m.save(3));\n'
        '  });\n'
        '}\n',
      ),
      <int>[5, 6, 7, 8],
    );
  });

  test('a captureAny wildcard overlaps and a mixed list does not', () {
    expect(
      violationLines(
        VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(1, 2));\n'
        '    verify(() => m.save(captureAny(), any()));\n'
        '    verify(() => m.load(1, any()));\n'
        '    verify(() => m.load(2, 3));\n'
        '  });\n'
        '}\n',
      ),
      <int>[4],
    );
  });

  test('a reset starts that receiver afresh and leaves others alone', () {
    expect(
      violationLines(
        VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(1));\n'
        '    verify(() => o.save(1));\n'
        '    reset(m);\n'
        '    verify(() => m.save(1));\n'
        '    verify(() => o.save(1));\n'
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      <int>[7, 8],
    );
  });

  test('ignores a targeted verify and a verify without arguments', () {
    expect(
      violationLines(
        VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    x.verify(() => m.save(1));\n'
        '    x.verify(() => m.save(1));\n'
        '    verify();\n'
        '    verify();\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
