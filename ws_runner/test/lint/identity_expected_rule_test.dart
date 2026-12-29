import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String _wrapperMessage =
    'Some(…) around a collection or record compares it by identity; '
    'unwrap the result (`getOrElse`/`fold`) and compare the value, or '
    'match it with `isRightThat`/`isLeftThat`/`isSomeThat`/`isNone` '
    'from test_support';
const String _recordMessage =
    'a record holding a collection literal compares it by identity; '
    'destructure the record and compare each field';

void main() {
  test('flags Right, Left, Some and Option.of around a collection or record', () {
    expect(
      violationLines(
        const IdentityExpectedRule(),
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
        const IdentityExpectedRule(),
        'void f() { expect(r, (a: <int>[1], b: 2)); }\n',
      ),
      <int>[1],
    );
  });

  test('allows wrapped scalars and plain collections', () {
    expect(
      violationLines(
        const IdentityExpectedRule(),
        'void f() {\n'
        '  expect(r, const Right<String, int>(1));\n'
        '  expect(r, <int>[1]);\n'
        '  expect(r, (1, 2));\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('names the wrapper or the record message for each shape', () {
    expect(
      violationMessages(
        const IdentityExpectedRule(),
        'void f() {\n'
        '  expect(r, Some((<int>[1], 2)));\n'
        '  expect(r, (m: {1: 2}, n: 1));\n'
        '}\n',
      ),
      <String>['2 $_wrapperMessage', '3 $_recordMessage'],
    );
  });

  test('flags a set or map literal in a record field', () {
    expect(
      violationLines(
        const IdentityExpectedRule(),
        'void f() { expect(r, (m: <String, int>{}, s: {1})); }\n',
      ),
      <int>[1],
    );
  });

  test('does not look inside a nested record field', () {
    expect(
      violationLines(
        const IdentityExpectedRule(),
        'void f() { expect(r, (a: (<int>[1], 2), b: 1)); }\n',
      ),
      isEmpty,
    );
  });

  test('allows an unlisted wrapper, a call argument and a named argument', () {
    expect(
      violationLines(
        const IdentityExpectedRule(),
        'void f() {\n'
        '  expect(r, Future(<int>[1]));\n'
        '  expect(r, Right(f(<int>[1])));\n'
        '  expect(r, Some(x));\n'
        '  expect(r, Right(value: <int>[1]));\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('unwraps a bare equals to check the record inside it', () {
    expect(
      violationLines(
        const IdentityExpectedRule(),
        'void f() {\n'
        '  expect(r, equals(<int>[1]));\n'
        '  expect(r, equals((a: <int>[1])));\n'
        '  expect(r, x.equals(Right(<int>[1])));\n'
        '}\n',
      ),
      <int>[3],
    );
  });

  test('skips a file that never mentions expect', () {
    expect(
      violationLines(
        const IdentityExpectedRule(),
        'void f() { check(r, Right(<int>[1])); }\n',
      ),
      isEmpty,
    );
  });
}
