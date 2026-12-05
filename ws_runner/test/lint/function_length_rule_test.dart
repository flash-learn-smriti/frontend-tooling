import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/a.dart';
  List<String> run(String src) =>
      violationMessages(FunctionLengthRule(maxLines: 3), src, path: path);

  test('flags functions, methods and constructors with long bodies', () {
    expect(
      run(
        'void f() {\n  a;\n  b;\n}\n'
        'class A {\n'
        '  A() {\n  a;\n  }\n'
        '  A.named() {\n  a;\n  b;\n  }\n'
        '  int get g =>\n      1 +\n      2 +\n      3;\n'
        '}\n',
      ),
      <Matcher>[
        startsWith('1 f has a 4-line body'),
        startsWith('9 constructor named has a 4-line body'),
        startsWith('13 g has a 4-line body'),
      ],
    );
  });

  test('a local function counts toward its enclosing function only', () {
    expect(run('void f() {\n  void g() {\n  }\n}\n'), <Matcher>[
      startsWith('1 f has a 4-line body'),
    ]);
  });

  test('the default limit is 60', () {
    expect(FunctionLengthRule().maxLines, 60);
  });
}
