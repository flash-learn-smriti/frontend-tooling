import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/a.dart';
  List<int> run(String src) =>
      violationLines(EnumSwitchWildcardRule(), src, path: path);

  test('flags a wildcard arm in an enum switch expression', () {
    expect(
      run(
        'int f(ColorEnum c) => switch (c) {\n'
        '  ColorEnum.red => 1,\n'
        '  _ => 2,\n'
        '};\n',
      ),
      <int>[3],
    );
  });

  test('flags default and case _ in an enum switch statement', () {
    expect(
      run(
        'void f(ColorEnum c) {\n'
        '  switch (c) {\n'
        '    case ColorEnum.red:\n'
        '      return;\n'
        '    default:\n'
        '      return;\n'
        '  }\n'
        '  switch (c) {\n'
        '    case ColorEnum.red:\n'
        '      return;\n'
        '    case _:\n'
        '      return;\n'
        '  }\n'
        '}\n',
      ),
      <int>[5, 11],
    );
  });

  test('passes exhaustive enum switches, guarded and non-enum wildcards', () {
    expect(
      run(
        'int f(ColorEnum c, int n) => switch (c) {\n'
        '  ColorEnum.red => switch (n) { 1 => 1, _ => 0 },\n'
        '  ColorEnum.blue => 2,\n'
        '};\n'
        'int g(Object o) => switch (o) { Color.red => 1, _ => 0 };\n'
        'int h(Failure f) => switch (f) {\n'
        '  ServerFailure(reason: ErrorReasonEnum.x) => 1,\n'
        '  _ => 0,\n'
        '};\n',
      ),
      isEmpty,
    );
  });
}
