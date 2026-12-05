import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags Right, Left, Some and Option.of around a collection or record', () {
    expect(
      violationLines(
        IdentityExpectedRule(),
        'void f() {\n'
        '  expect(r, Right(<int>[1]));\n'
        '  expect(r, const Left<String, Map<String, int>>(<String, int>{}));\n'
        '  expect(r, Some((1, 2)));\n'
        '  expect(r, equals(Option.of(<int>{1})));\n'
        '}\n',
      ),
      <int>[2, 3, 4, 5],
    );
  });

  test('flags a record literal holding a collection literal', () {
    expect(
      violationLines(
        IdentityExpectedRule(),
        'void f() { expect(r, (a: <int>[1], b: 2)); }\n',
      ),
      <int>[1],
    );
  });

  test('allows wrapped scalars and plain collections', () {
    expect(
      violationLines(
        IdentityExpectedRule(),
        'void f() {\n'
        '  expect(r, const Right<String, int>(1));\n'
        '  expect(r, <int>[1]);\n'
        '  expect(r, (1, 2));\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
