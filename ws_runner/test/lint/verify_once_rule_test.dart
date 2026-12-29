import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String _alreadyVerified =
    '4 `m.save` is already verified in this test; merge into one verify '
    'with `.called(n)`, or one verifyInOrder';

void main() {
  test('flags a call verified twice with the same arguments', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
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
          const VerifyOnceRule(),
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
        const VerifyOnceRule(),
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
        const VerifyOnceRule(),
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
        const VerifyOnceRule(),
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
        const VerifyOnceRule(),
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
        const VerifyOnceRule(),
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

  test('a verify without an expression closure or with a block body is not tracked', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(m.save(1));\n'
        '    verify(m.save(1));\n'
        '    verify(() {\n'
        '      m.save(1);\n'
        '    });\n'
        '    verify(() {\n'
        '      m.save(1);\n'
        '    });\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('an expression closure without a receiver call is not tracked', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => save(1));\n'
        '    verify(() => save(1));\n'
        '    verify(() => m.count);\n'
        '    verify(() => m.count);\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('verifyInOrder skips spreads and non-list arguments', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verifyInOrder(calls);\n'
        '    verifyInOrder(calls);\n'
        '    verifyInOrder(<void Function()>[...calls, () => m.save(1), () => m.save(1)]);\n'
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      <int>[5, 6],
    );
  });

  test('a verify outside any function body is not tracked', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'final Object a = verify(() => m.save(1));\n'
        'final Object b = verify(() => m.save(1));\n',
      ),
      isEmpty,
    );
  });

  test('a nested closure keeps its verifies apart from the enclosing test', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    run(() {\n'
        '      verify(() => m.save(1));\n'
        '      verify(() => m.save(1));\n'
        '    });\n'
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      <int>[5],
    );
  });

  test(
    'a different method or receiver with the same arguments is not a repeat',
    () {
      expect(
        violationLines(
          const VerifyOnceRule(),
          'void main() {\n'
          '  test("a", () {\n'
          '    verify(() => m.save(1));\n'
          '    verify(() => m.load(1));\n'
          '    verify(() => o.save(1));\n'
          '  });\n'
          '}\n',
        ),
        isEmpty,
      );
    },
  );

  test('a zero-argument verify does not overlap a call with arguments', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.close());\n'
        '    verify(() => m.close(1));\n'
        '    verify(() => m.save(any()));\n'
        '    verify(() => m.save());\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('calls with different named argument names do not overlap', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        "    verify(() => m.save(a: any(named: 'a')));\n"
        "    verify(() => m.save(b: any(named: 'b')));\n"
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('a named wildcard does not overlap a positional argument', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        "    verify(() => m.save(a: any(named: 'a')));\n"
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('a wildcard still overlaps the same names in another order', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        "    verify(() => m.save(a: any(named: 'a'), b: any(named: 'b')));\n"
        "    verify(() => m.save(b: any(named: 'b'), a: any(named: 'a')));\n"
        '  });\n'
        '}\n',
      ),
      <int>[4],
    );
  });

  test('any() overlaps any() and a positional one overlaps any()', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(any()));\n'
        '    verify(() => m.save(any()));\n'
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      <int>[4, 5],
    );
  });

  test('two zero-argument verifies of one method overlap', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.close()).called(1);\n'
        '    verify(() => m.close());\n'
        '  });\n'
        '}\n',
      ),
      <int>[4],
    );
  });

  test('clearInteractions and reset clear every receiver argument only', () {
    expect(
      violationLines(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(1));\n'
        '    verify(() => o.save(1));\n'
        '    clearInteractions(m, o);\n'
        '    verify(() => m.save(1));\n'
        '    verify(() => o.save(1));\n'
        '    x.reset(m);\n'
        '    verify(() => m.save(1));\n'
        '    reset();\n'
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      <int>[9, 11],
    );
  });

  test('the violation message names the receiver and method', () {
    expect(
      violationMessages(
        const VerifyOnceRule(),
        'void main() {\n'
        '  test("a", () {\n'
        '    verify(() => m.save(1));\n'
        '    verify(() => m.save(1));\n'
        '  });\n'
        '}\n',
      ),
      <String>[_alreadyVerified],
    );
  });

  test('check skips a source without verify and needs no unit', () {
    expect(const VerifyOnceRule().check(kTestPath, 'void main() {}'), isEmpty);
  });
}
