import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String _kLibPath = 'packages/foo/lib/src/a.dart';
const String _kMessage =
    '1 a doc comment links private _kGap, which readers of the API cannot see; '
    'state the value in words or drop the brackets';

void main() {
  test('flags a doc line linking a private const in brackets', () {
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        '/// Spaced by [_kGap].\n'
        'const double kGap = 8;\n',
        path: _kLibPath,
      ),
      <int>[1],
    );
  });

  test('flags a bracket link to a private member of a private name', () {
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        '/// Padding from [_kPad.left].\n'
        'const double kPad = 8;\n',
        path: _kLibPath,
      ),
      <int>[1],
    );
  });

  test('flags a bracket link to a private member of a type', () {
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        'class Ui {\n'
        '  /// Same as [Ui._kGap].\n'
        '  static const double gap = 8;\n'
        '  static const double _kGap = 8;\n'
        '}\n',
        path: _kLibPath,
      ),
      <int>[2],
    );
  });

  test('names the rule and the fix in the violation message', () {
    expect(
      violationMessages(
        const PrivateDocLinkRule(),
        '/// Spaced by [_kGap].\n'
        'const double kGap = 8;\n',
        path: _kLibPath,
      ),
      <String>[_kMessage],
    );
  });

  test('flags each doc line that links a private name', () {
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        '/// Spaced by [_kGap].\n'
        'const double kGap = 8;\n'
        '/// Padded by [_kPad].\n'
        'const double kPad = 8;\n'
        'const double _kGap = 8;\n'
        'const double _kPad = 8;\n',
        path: _kLibPath,
      ),
      <int>[1, 3],
    );
  });

  test('ignores public bracket references and types', () {
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        '/// Spaced by [kGap] and [List<int>].\n'
        'const double kGap = 8;\n'
        '/// Plain text, no brackets, mentions _kGap.\n'
        'const double kPad = 8;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('ignores a private name in a non-doc comment', () {
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        '// Spaced by [_kGap].\n'
        'const double kGap = 8;\n'
        'const double _kGap = 8;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('ignores a doc-like sequence inside a string literal', () {
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        "const String kDoc = 'a /// [_kGap] b';\n"
        'const double _kGap = 8;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('checks only hand-written lib sources of apps, packages and tool', () {
    const String source = '/// Spaced by [_kGap].\nconst double kGap = 8;\n';
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        source,
        path: 'apps/smriti/lib/a.dart',
      ),
      <int>[1],
    );
    expect(
      violationLines(
        const PrivateDocLinkRule(),
        source,
        path: 'tool/x/lib/a.dart',
      ),
      <int>[1],
    );
    expect(violationLines(const PrivateDocLinkRule(), source), isEmpty);
  });

  test('a lint-allow directive on the line suppresses the violation', () {
    expect(
      LintEngine(<LintRule>[const PrivateDocLinkRule()]).run(<String, String>{
        _kLibPath:
            '// lint-allow: smriti/private-doc-link — the bracket names the '
            'private field on purpose\n'
            '/// Spaced by [_kGap].\n'
            'const double kGap = 8;\n'
            'const double _kGap = 8;\n',
      }),
      isEmpty,
    );
  });
}
