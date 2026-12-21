import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test(
    'flags a top-level const or final without a k prefix and suggests one',
    () {
      expect(
        violationMessages(
          TestConstantsRule(),
          "const String id = 'a';\nfinal _rows = <int>[];\n",
        ),
        <String>[
          '1 top-level const `id` needs a k prefix: `kId`',
          '2 top-level final `_rows` needs a k prefix: `_kRows`',
        ],
      );
    },
  );

  test('allows k-prefixed names, vars, and locals', () {
    expect(
      violationLines(
        TestConstantsRule(),
        'const int kMax = 1;\n'
        'final _kRows = <int>[];\n'
        'int counter = 0;\n'
        'void main() { const int local = 1; }\n',
      ),
      isEmpty,
    );
  });
}
