import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags addTearDown disposing a SemanticsHandle', () {
    expect(
      violationLines(
        const EndOfTestTeardownRule(),
        'Future<void> f(WidgetTester tester) async {\n'
        '  final SemanticsHandle h = tester.ensureSemantics();\n'
        '  addTearDown(h.dispose);\n'
        '  final g = tester.ensureSemantics();\n'
        '  addTearDown(() => g.dispose());\n'
        '}\n',
      ),
      <int>[3, 5],
    );
  });

  test('flags a debug override assigned outside withTargetPlatform', () {
    expect(
      violationLines(
        const EndOfTestTeardownRule(),
        'void f() {\n'
        '  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;\n'
        '  foundation.debugDefaultTargetPlatformOverride = null;\n'
        '}\n'
        'void withTargetPlatform() {\n'
        '  debugDefaultTargetPlatformOverride = null;\n'
        '}\n',
      ),
      <int>[2, 3],
    );
  });

  test('allows disposing at the end of the body and other teardowns', () {
    expect(
      violationLines(
        const EndOfTestTeardownRule(),
        'Future<void> f(WidgetTester tester) async {\n'
        '  final SemanticsHandle h = tester.ensureSemantics();\n'
        '  addTearDown(controller.dispose);\n'
        '  h.dispose();\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
