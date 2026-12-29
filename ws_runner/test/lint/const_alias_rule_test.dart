import 'package:test/test.dart';
import 'package:ws_runner/src/lint/const_alias_rule.dart';

import 'support/run_rule.dart';

const String _kLibPath = 'packages/foo/lib/src/a.dart';

void main() {
  test('flags a public top-level const aliasing an unused private', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap = _kGap;\n',
        path: _kLibPath,
      ),
      <int>[2],
    );
  });

  test('flags a public static const aliasing an unused private', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'class Ui {\n'
        '  static const double _kGap = 8;\n'
        '  static const double gap = _kGap;\n'
        '}\n',
        path: _kLibPath,
      ),
      <int>[3],
    );
  });

  test('names the public and private consts in the violation message', () {
    expect(
      violationMessages(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap = _kGap;\n',
        path: _kLibPath,
      ),
      <String>[
        '2 kGap only aliases _kGap; initialise kGap with the value and delete _kGap',
      ],
    );
  });

  test('flags each public alias in one file', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap = _kGap;\n'
        'const double _kPad = 4;\n'
        'const double kPad = _kPad;\n',
        path: _kLibPath,
      ),
      <int>[2, 4],
    );
  });

  test('allows a private const that another reference in the file uses', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap = _kGap;\n'
        'const double kDouble = _kGap * 2;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows a private const read inside a function body', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap = _kGap;\n'
        'double pad() => _kGap;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows a private static read by another static', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'class Ui {\n'
        '  static const double _kGap = 8;\n'
        '  static const double gap = _kGap;\n'
        '  static const double pad = _kGap * 2;\n'
        '}\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows a public const initialised with its own value', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap = 8;\n'
        'const double kPad = _kGap + 0;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows a public const that aliases another public const', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double kBase = 8;\n'
        'const double kGap = kBase;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows an alias of a private const declared in another class', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'class A {\n'
        '  static const double _kGap = 8;\n'
        '}\n'
        'class B {\n'
        '  static const double gap = _kGap;\n'
        '}\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows a private initializer not declared in the same file', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double kGap = _kGap;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows a body-only private read when no const is declared', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'int f() {\n'
        '  final int n = _x;\n'
        '  return n;\n'
        '}\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('flags an alias the formatter wrapped onto the line after =', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap =\n'
        '    _kGap;\n',
        path: _kLibPath,
      ),
      <int>[2],
    );
  });

  test('allows a wrapped initializer that is an expression, not an alias', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kGap =\n'
        '    _kGap + 0;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows a public const when the only private is not const', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double kGap = 8;\n'
        'final double _x = 1;\n'
        'final double kPad = _x;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('allows two public aliases of one private const', () {
    expect(
      violationLines(
        const ConstAliasRule(),
        'const double _kGap = 8;\n'
        'const double kA = _kGap;\n'
        'const double kB = _kGap;\n',
        path: _kLibPath,
      ),
      isEmpty,
    );
  });

  test('checks only hand-written lib sources of apps, packages and tool', () {
    const String source =
        'const double _kGap = 8;\nconst double kGap = _kGap;\n';
    expect(
      violationLines(
        const ConstAliasRule(),
        source,
        path: 'apps/smriti/lib/a.dart',
      ),
      <int>[2],
    );
    expect(
      violationLines(const ConstAliasRule(), source, path: 'tool/x/lib/a.dart'),
      <int>[2],
    );
    expect(violationLines(const ConstAliasRule(), source), isEmpty);
  });
}
