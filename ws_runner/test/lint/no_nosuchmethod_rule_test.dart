import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags a noSuchMethod override in lib', () {
    expect(
      violationLines(
        NoNoSuchMethodRule(),
        'class A {\n'
        '  @override\n'
        '  dynamic noSuchMethod(Invocation i) => null;\n'
        '}\n',
        path: 'packages/a/lib/a.dart',
      ),
      <int>[2],
    );
  });

  test('ignores tests and other methods', () {
    final NoNoSuchMethodRule r = NoNoSuchMethodRule();
    expect(r.appliesTo('packages/a/test/a_test.dart'), isFalse);
    expect(
      violationLines(
        r,
        'class A { void f() {} }\n',
        path: 'packages/a/lib/a.dart',
      ),
      isEmpty,
    );
  });
}
