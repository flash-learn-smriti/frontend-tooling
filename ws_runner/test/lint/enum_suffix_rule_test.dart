import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/a.dart';

  test('flags an enum that does not end in Enum', () {
    expect(
      violationMessages(
        EnumSuffixRule(),
        'enum ColorEnum { a }\n\nenum Shade { b }\n',
        path: path,
      ),
      <String>['3 rename enum Shade to ShadeEnum'],
    );
  });

  test('applies to apps and packages lib only', () {
    final EnumSuffixRule r = EnumSuffixRule();
    expect(r.appliesTo(path), isTrue);
    expect(r.appliesTo('packages/a/test/a_test.dart'), isFalse);
    expect(r.appliesTo('tool/x/lib/a.dart'), isFalse);
  });
}
