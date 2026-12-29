import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags unorderedEquals, containsAll and anyElement', () {
    expect(
      violationLines(
        const UnorderedMatchersRule(),
        'void f() {\n'
        '  expect(a, unorderedEquals(<int>[1]));\n'
        '  expect(a, containsAll(<int>[1]));\n'
        '  expect(a, anyElement(1));\n'
        '}\n',
      ),
      <int>[2, 3, 4],
    );
  });

  test('a lint-allow with a reason silences one use', () {
    expect(
      violationLines(
        const UnorderedMatchersRule(),
        'void f() {\n'
        '  // lint-allow: smriti/unordered-matchers — a set has no order\n'
        '  expect(a, unorderedEquals(<int>[1]));\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('allows ordered matchers', () {
    expect(
      violationLines(
        const UnorderedMatchersRule(),
        'void f() { expect(a, orderedEquals(<int>[1])); }\n',
      ),
      isEmpty,
    );
  });
}
