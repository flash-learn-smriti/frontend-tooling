import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const String _kConfig = 'packages/core/lib/src/config/ui_config.dart';

String _core(List<String> members) =>
    'abstract final class UiConfig {\n'
    '${members.map((String m) => '  static const double $m = 1;\n').join()}'
    '}\n';

const String _kOnlyDeck =
    '$_kConfig:2 UiConfig.tileHeight is used only by feature_deck: '
    'move it into that package';

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    UiConfigSharedRule(config: fixtureLint.uiConfig),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  setUpAll(kFixtureHost.applyLayout);
  test("accepts a member two packages' lib use (A1)", () {
    expect(
      _run(<String, String>{
        _kConfig: _core(<String>['tileHeight']),
        'packages/design/lib/src/a.dart': 'final x = UiConfig.tileHeight;\n',
        'packages/feature_deck/lib/src/b.dart':
            'final y = UiConfig.tileHeight;\n',
      }),
      isEmpty,
    );
  });

  test(
    "flags a member only one package's lib uses, naming the package (A2)",
    () {
      expect(
        _run(<String, String>{
          _kConfig: _core(<String>['tileHeight']),
          'packages/feature_deck/lib/src/a.dart':
              'final x = UiConfig.tileHeight;\n',
          'packages/feature_deck/lib/src/b.dart':
              'final y = UiConfig.tileHeight;\n',
        }),
        <String>[_kOnlyDeck],
      );
    },
  );

  test("another package's test does not make a member shared (A3)", () {
    expect(
      _run(<String, String>{
        _kConfig: _core(<String>['tileHeight']),
        'packages/feature_deck/lib/src/a.dart':
            'final x = UiConfig.tileHeight;\n',
        'packages/design/test/a_test.dart': 'final y = UiConfig.tileHeight;\n',
      }),
      <String>[_kOnlyDeck],
    );
  });

  test('flags a member nothing references, or only comments mention, as unused (A4)', () {
    expect(
      _run(<String, String>{
        _kConfig: _core(<String>['tileHeight']),
        'packages/design/lib/src/a.dart': '// UiConfig.tileHeight\n',
        'packages/feature_deck/lib/src/b.dart':
            '/// See [UiConfig.tileHeight].\nfinal y = 1;\n',
      }),
      <String>['$_kConfig:2 UiConfig.tileHeight is unused: delete it'],
    );
  });

  test(
    'exempts spacing, motion and fontWeight members and cornerRadius (A5)',
    () {
      expect(
        _run(<String, String>{
          _kConfig: _core(<String>[
            'spacingMd',
            'motionShort',
            'fontWeightBold',
            'cornerRadius',
          ]),
        }),
        isEmpty,
      );
    },
  );

  test('reports on the declaration line in ui_config.dart (A2)', () {
    expect(
      _run(<String, String>{
        _kConfig:
            'abstract final class UiConfig {\n'
            '  static const double used = 1;\n'
            '\n'
            '  static const Duration lonely = Duration(\n'
            '    seconds: 1,\n'
            '  );\n'
            '}\n',
        'packages/design/lib/a.dart': 'final a = UiConfig.used;\n',
        'packages/feature_deck/lib/b.dart': 'final b = UiConfig.used;\n',
      }),
      <String>['$_kConfig:4 UiConfig.lonely is unused: delete it'],
    );
  });

  test('counts apps/smriti/lib as a package (A1)', () {
    expect(
      _run(<String, String>{
        _kConfig: _core(<String>['tileHeight']),
        'apps/smriti/lib/src/a.dart': 'final x = UiConfig.tileHeight;\n',
        'packages/feature_deck/lib/src/b.dart':
            'final y = UiConfig.tileHeight;\n',
      }),
      isEmpty,
    );
  });

  test('counts a reference split across lines (A2)', () {
    expect(
      _run(<String, String>{
        _kConfig: _core(<String>['tileHeight']),
        'packages/design/lib/src/a.dart':
            'final x = UiConfig\n    .tileHeight;\n',
        'packages/feature_deck/lib/src/b.dart':
            'final y = UiConfig.tileHeight;\n',
      }),
      isEmpty,
    );
  });

  test('ignores references in generated files (A3)', () {
    expect(
      _run(<String, String>{
        _kConfig: _core(<String>['tileHeight']),
        'packages/design/lib/src/a.g.dart': 'final x = UiConfig.tileHeight;\n',
        'packages/feature_deck/lib/src/b.dart':
            'final y = UiConfig.tileHeight;\n',
      }),
      <String>[_kOnlyDeck],
    );
  });

  group('staticMembersOf', () {
    CompilationUnit unitOf(String source) =>
        parseString(content: source, throwIfDiagnostics: false).unit;

    test(
      'lists static fields of the named class in order with name offsets',
      () {
        expect(
          staticMembersOf(
            unitOf(
              'abstract final class UiConfig {\n'
              '  static const double a = 1;\n'
              '  static const double bb = 2;\n'
              '}\n',
            ),
            'UiConfig',
          ),
          <(String, int)>[('a', 54), ('bb', 83)],
        );
      },
    );

    test('skips instance fields, methods and constructors', () {
      expect(
        staticMembersOf(
          unitOf(
            'abstract final class UiConfig {\n'
            '  final int inst = 1;\n'
            '  UiConfig();\n'
            '  static void m() {}\n'
            '  static const double kept = 1;\n'
            '}\n',
          ),
          'UiConfig',
        ),
        <(String, int)>[('kept', 111)],
      );
    });

    test('lists every variable of a multi-variable static declaration', () {
      expect(
        staticMembersOf(
          unitOf(
            'abstract final class UiConfig {\n'
            '  static const double a = 1, b = 2;\n'
            '}\n',
          ),
          'UiConfig',
        ),
        <(String, int)>[('a', 54), ('b', 61)],
      );
    });

    test('ignores other classes and non-class declarations of the name', () {
      expect(
        staticMembersOf(
          unitOf(
            'abstract final class Other {\n'
            '  static const double x = 1;\n'
            '}\n'
            'enum UiConfig { y }\n'
            'mixin UiConfig2 {}\n',
          ),
          'UiConfig',
        ),
        isEmpty,
      );
    });
  });
}
