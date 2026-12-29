import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String kSource =
      'Future<void> f(WidgetTester tester) async {\n'
      '  await tester.pumpAndSettle();\n'
      '  final g = tester.pumpAndSettle;\n'
      '}\n';

  test('flags a pumpAndSettle call and tear-off in a widget test', () {
    expect(violationLines(const PumpAndSettleRule(), kSource), <int>[2, 3]);
  });

  test(
    'tells a widget test to lint-allow and a device flow to bound the pump',
    () {
      expect(
        violationMessages(const PumpAndSettleRule(), kSource).first,
        contains('lint-allow: smriti/pump-and-settle'),
      );
      expect(
        violationMessages(
          const PumpAndSettleRule(),
          kSource,
          path: 'apps/smriti/integration_test/flows/f.dart',
        ).first,
        '2 pumpAndSettle in a device flow; use `pumpFor(tester, duration)` or '
        '`pumpUntilFound(tester, finder)` from test_support',
      );
    },
  );

  test('allows bounded pumps', () {
    expect(
      violationLines(
        const PumpAndSettleRule(),
        'Future<void> f(WidgetTester t) async { await t.pump(); }\n',
      ),
      isEmpty,
    );
  });
}
