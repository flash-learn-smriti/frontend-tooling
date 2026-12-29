import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String kSource = '''
void main() {
  setUpAll(() {
    registerFallbackValue(Foo());
  });
}
''';

  test('flags registerFallbackValue in a test file at its line', () {
    expect(violationLines(const FallbackValuesRule(), kSource), <int>[3]);
  });

  test('allows registerFallbackValue in flutter_test_config.dart', () {
    expect(
      violationLines(
        const FallbackValuesRule(),
        kSource,
        path: 'packages/foo/test/flutter_test_config.dart',
      ),
      isEmpty,
    );
  });

  test('applies to apps and packages tests, not tool tests or lib', () {
    const FallbackValuesRule r = FallbackValuesRule();
    expect(r.appliesTo('apps/smriti/test/a_test.dart'), isTrue);
    expect(r.appliesTo('packages/foo/test/support/harness.dart'), isTrue);
    expect(r.appliesTo('tool/agentctl/test/a_test.dart'), isFalse);
    expect(r.appliesTo('packages/foo/lib/a.dart'), isFalse);
  });

  test('ignores a method named registerFallbackValue on another object', () {
    expect(
      violationLines(
        const FallbackValuesRule(),
        'void f() { x.registerFallbackValue(1); }\n',
      ),
      isEmpty,
    );
  });
}
