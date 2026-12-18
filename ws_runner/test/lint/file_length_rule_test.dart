import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/a.dart';

  test('flags a lib file past the limit at its first declaration', () {
    expect(
      violationMessages(
        FileLengthRule(maxLines: 3),
        "import 'a.dart';\n\nint a = 1;\nint b = 2;\n",
        path: path,
      ),
      <Matcher>[startsWith('3 4 lines')],
    );
  });

  test('passes a file at the limit, and the default limit is 400', () {
    expect(
      violationLines(
        FileLengthRule(maxLines: 3),
        'int a = 1;\nint b = 2;\nint c = 3;\n',
        path: path,
      ),
      isEmpty,
    );
    expect(FileLengthRule().maxLines, 400);
  });

  test('applies to apps and packages lib only', () {
    expect(FileLengthRule().appliesTo('packages/a/test/a_test.dart'), isFalse);
  });
}
