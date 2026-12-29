import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';
import 'support/run_rule.dart';

const String _kUi = 'packages/feature_x/lib/src/presentation/widgets/a.dart';

void main() {
  setUpAll(kFixtureHost.applyLayout);

  group('HardCodedColorRule', () {
    test('a Color call without a positional argument is not flagged', () {
      expect(
        violationLines(
          const HardCodedColorRule(),
          'final a = Color();\nfinal b = Color(alpha: 0xFF);\n',
          path: _kUi,
        ),
        isEmpty,
      );
    });

    test('only the first positional argument decides a Color literal', () {
      expect(
        violationLines(
          const HardCodedColorRule(),
          'final a = Color(alpha, 0xFF);\n'
          'final b = Color(1.5);\n',
          path: _kUi,
        ),
        <int>[2],
      );
    });

    test(
      'other callees and Color methods outside the list are not flagged',
      () {
        expect(
          violationLines(
            const HardCodedColorRule(),
            'final a = Colorful(0xFF);\n'
            'final b = Color.lerp(a, b, 0.5);\n',
            path: _kUi,
          ),
          isEmpty,
        );
      },
    );

    test('reports the exact message for a literal, fromARGB and Colors', () {
      expect(
        violationMessages(
          const HardCodedColorRule(),
          'final a = Color(0xFF000000);\n'
          'final b = Color.fromARGB(255, 1, 2, 3);\n'
          'final c = Colors.white;\n',
          path: _kUi,
        ),
        <String>[
          '1 hard-coded `Color`; use a `ColorScheme` role',
          '2 hard-coded `Color.fromARGB`; use a `ColorScheme` role',
          '3 hard-coded `Colors.white`; use a `ColorScheme` role (only `Colors.transparent` is allowed)',
        ],
      );
    });

    test('Color and Colors findings come back ordered by line', () {
      expect(
        violationLines(
          const HardCodedColorRule(),
          'final a = Colors.white;\nfinal b = Color(0xFF);\n',
          path: _kUi,
        ),
        <int>[1, 2],
      );
    });
  });
}
