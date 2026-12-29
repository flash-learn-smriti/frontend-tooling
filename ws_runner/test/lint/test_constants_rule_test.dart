import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test(
    'flags a top-level const or final without a k prefix and suggests one',
    () {
      expect(
        violationMessages(
          const TestConstantsRule(),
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
        const TestConstantsRule(),
        'const int kMax = 1;\n'
        'final _kRows = <int>[];\n'
        'int counter = 0;\n'
        'void main() { const int local = 1; }\n',
      ),
      isEmpty,
    );
  });

  test('checks every name of a multi-variable declaration', () {
    expect(
      violationMessages(
        const TestConstantsRule(),
        'const int bad = 1, kGood = 2, _c = 3;\n',
      ),
      <String>[
        '1 top-level const `bad` needs a k prefix: `kBad`',
        '1 top-level const `_c` needs a k prefix: `_kC`',
      ],
    );
  });

  test('flags a lowercase letter right after the k', () {
    expect(
      violationMessages(const TestConstantsRule(), 'const int kmax = 1;\n'),
      <String>['1 top-level const `kmax` needs a k prefix: `kKmax`'],
    );
  });

  test('accepts a digit right after the k', () {
    expect(
      violationLines(const TestConstantsRule(), 'const int k1 = 1;\n'),
      isEmpty,
    );
  });

  test('flags a capital K as not a k prefix, keeping the underscore', () {
    expect(
      violationMessages(const TestConstantsRule(), 'final _Krows = 1;\n'),
      <String>['1 top-level final `_Krows` needs a k prefix: `_kKrows`'],
    );
  });

  test('skips class members', () {
    expect(
      violationLines(
        const TestConstantsRule(),
        'class W {\n'
        '  static const int limit = 1;\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
