import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const String _kPkg = 'packages/feature_x';
const String _kConfig = '$_kPkg/lib/src/config/x_ui_config.dart';
const String _kConfigSource =
    'abstract final class XUiConfig {\n'
    '  static const double gap = 1;\n'
    '}\n';
const String _kUse = 'final double g = XUiConfig.gap;\n';
const String _kConst =
    "import 'package:meta/meta.dart';\n"
    '\n'
    '@visibleForTesting\n'
    'const double tileGap = 1;\n';

const String _kOneLibrary =
    '$_kConfig:2 XUiConfig.gap is used only by $_kPkg/lib/src/a.dart: '
    'move it there as a private const, or a @visibleForTesting '
    'const when its tests use it';
const String _kNoTest =
    '$_kPkg/lib/src/a.dart:4 tileGap is @visibleForTesting, but no test '
    'of feature_x uses it: make it private';
const String _kOtherLib =
    "$_kConfig:2 XUiConfig.gap is used by feature_y's lib too: "
    'move it into the shared UiConfig';

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    UiConfigLocalRule(config: fixtureLint.uiConfig),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  setUpAll(kFixtureHost.applyLayout);
  test('accepts a package member two libraries use (A6)', () {
    expect(
      _run(<String, String>{
        _kConfig: _kConfigSource,
        '$_kPkg/lib/src/a.dart': _kUse,
        '$_kPkg/lib/src/b.dart': _kUse,
      }),
      isEmpty,
    );
  });

  test('flags a package member one library and its part use, naming the library (A7)', () {
    expect(
      _run(<String, String>{
        _kConfig: _kConfigSource,
        '$_kPkg/lib/src/a.dart': "part 'a_part.dart';\n\n$_kUse",
        '$_kPkg/lib/src/a_part.dart':
            "part of 'a.dart';\n\nfinal double h = XUiConfig.gap;\n",
      }),
      <String>[_kOneLibrary],
    );
  });

  test("accepts a package member another package's test uses (A8)", () {
    expect(
      _run(<String, String>{
        _kConfig: _kConfigSource,
        '$_kPkg/lib/src/a.dart': _kUse,
        'apps/smriti/test/a_test.dart': _kUse,
      }),
      isEmpty,
    );
  });

  test('flags a package member nothing references as unused (A4)', () {
    expect(
      _run(<String, String>{
        _kConfig: _kConfigSource,
        '$_kPkg/lib/src/a.dart': '// XUiConfig.gap\n',
      }),
      <String>['$_kConfig:2 XUiConfig.gap is unused: delete it'],
    );
  });

  test('flags a @visibleForTesting top-level const no test uses (A9)', () {
    expect(
      _run(<String, String>{
        '$_kPkg/lib/src/a.dart': _kConst,
        'packages/feature_y/test/a_test.dart': 'final double g = tileGap;\n',
      }),
      <String>[_kNoTest],
    );
  });

  test('accepts a @visibleForTesting top-level const a test of its package uses (A9)', () {
    expect(
      _run(<String, String>{
        '$_kPkg/lib/src/a.dart': _kConst,
        '$_kPkg/test/src/a_test.dart': 'final double g = tileGap;\n',
      }),
      isEmpty,
    );
  });

  test('never flags a private top-level const (A9)', () {
    expect(
      _run(<String, String>{
        '$_kPkg/lib/src/a.dart': _kConst.replaceAll('tileGap', '_tileGap'),
      }),
      isEmpty,
    );
  });

  test("flags a package member another package's lib uses, telling to move it to core (A6)", () {
    expect(
      _run(<String, String>{
        _kConfig: _kConfigSource,
        '$_kPkg/lib/src/a.dart': _kUse,
        '$_kPkg/lib/src/b.dart': _kUse,
        'packages/feature_y/lib/src/c.dart': _kUse,
      }),
      <String>[_kOtherLib],
    );
  });

  test('sorts the unused member and unused @visibleForTesting const by line', () {
    expect(
      _run(<String, String>{
        _kConfig:
            "import 'package:meta/meta.dart';\n"
            '\n'
            '@visibleForTesting\n'
            'const double tileGap = 1;\n'
            '\n'
            'abstract final class XUiConfig {\n'
            '  static const double gap = 1;\n'
            '}\n',
      }),
      <String>[
        '$_kConfig:4 tileGap is @visibleForTesting, but no test of feature_x uses it: make it private',
        '$_kConfig:7 XUiConfig.gap is unused: delete it',
      ],
    );
  });

  test('ignores package classes outside the config directory (A4)', () {
    expect(
      _run(<String, String>{'$_kPkg/lib/src/a.dart': _kConfigSource}),
      isEmpty,
    );
  });

  test(
    'ignores classes not ending in the core name, and the core itself (A4)',
    () {
      expect(
        _run(<String, String>{
          _kConfig:
              'abstract final class XThemeConfig {\n'
              '  static const double gap = 1;\n'
              '}\n'
              'abstract final class UiConfig {\n'
              '  static const double core = 1;\n'
              '}\n',
        }),
        isEmpty,
      );
    },
  );

  test('reports nothing in test files, even an unused member or const', () {
    expect(
      _run(<String, String>{
        '$_kPkg/test/src/a_test.dart':
            '$_kConfigSource\n'
            '@visibleForTesting\n'
            'const double tileGap = 1;\n',
      }),
      isEmpty,
    );
  });

  test('ignores a non-const @visibleForTesting top-level variable (A9)', () {
    expect(
      _run(<String, String>{
        '$_kPkg/lib/src/a.dart':
            '@visibleForTesting\n'
            'final double tileGap = 1;\n',
      }),
      isEmpty,
    );
  });
}
