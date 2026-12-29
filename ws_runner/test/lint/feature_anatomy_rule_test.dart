import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

void main() {
  setUpAll(kFixtureHost.applyLayout);
  const String base = 'packages/feature_deck';
  Map<String, String> complete() => <String, String>{
    '$base/pubspec.yaml': 'name: feature_deck\n',
    for (final String f in featureAnatomy(
      fixtureLint.featureAnatomy!.requiredFiles,
      'feature_deck',
      'deck',
    ))
      '$base/$f': f.endsWith('_scope.dart')
          ? "const String scopeName = 'deckScope';\n"
          : '',
  };
  List<String> run(Map<String, String> s) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      FeatureAnatomyRule(config: fixtureLint.featureAnatomy),
    ]).run(s))
      '${v.path}:${v.line} ${v.message}',
  ];

  test('passes a complete feature package', () {
    expect(run(complete()), isEmpty);
  });

  test('reports each missing file on the pubspec', () {
    final Map<String, String> s = complete()
      ..remove('$base/AGENTS.md')
      ..remove('$base/lib/l10n/deck_bn.arb');
    expect(run(s), <String>[
      '$base/pubspec.yaml:1 feature_deck is missing `AGENTS.md`',
      '$base/pubspec.yaml:1 feature_deck is missing `lib/l10n/deck_bn.arb`',
    ]);
  });

  test('flags a scope file holding more than its one const String', () {
    final Map<String, String> s = complete()
      ..['$base/lib/src/deck_scope.dart'] =
          "const String scopeName = 'deckScope';\nconst int x = 1;\n";
    expect(run(s), <String>[
      "$base/lib/src/deck_scope.dart:1 holds exactly one top-level `const String scopeName = '…';`",
    ]);
  });

  test('flags an empty scope file on the scope file', () {
    final Map<String, String> s = complete()
      ..['$base/lib/src/deck_scope.dart'] = '\n\n';
    expect(run(s), <String>[
      "$base/lib/src/deck_scope.dart:1 holds exactly one top-level `const String scopeName = '…';`",
    ]);
  });

  test('blank lines around the one scope const are not counted', () {
    final Map<String, String> s = complete()
      ..['$base/lib/src/deck_scope.dart'] =
          "\n  \nconst String scopeName = 'deckScope';\n\n";
    expect(run(s), isEmpty);
  });

  test(
    'a scope const of another type or without a quoted value is flagged',
    () {
      for (final String scope in <String>[
        'const int scopeName = 1;\n',
        'const String scopeName = deckScope;\n',
        "final String scopeName = 'deckScope';\n",
      ]) {
        final Map<String, String> s = complete()
          ..['$base/lib/src/deck_scope.dart'] = scope;
        expect(run(s), hasLength(1), reason: scope);
      }
    },
  );

  test('an empty quoted scope value still passes', () {
    final Map<String, String> s = complete()
      ..['$base/lib/src/deck_scope.dart'] = "const String scopeName = '';\n";
    expect(run(s), isEmpty);
  });

  test('a missing scope file is reported as a missing file only', () {
    final Map<String, String> s = complete()
      ..remove('$base/lib/src/deck_scope.dart');
    expect(run(s), <String>[
      '$base/pubspec.yaml:1 feature_deck is missing `lib/src/deck_scope.dart`',
    ]);
  });

  test('each feature is checked against its own name', () {
    final Map<String, String> s = complete()
      ..['packages/feature_map/pubspec.yaml'] = 'name: feature_map\n';
    expect(run(s), <String>[
      'packages/feature_map/pubspec.yaml:1 feature_map is missing `AGENTS.md`',
      'packages/feature_map/pubspec.yaml:1 feature_map is missing `analysis_options.yaml`',
      'packages/feature_map/pubspec.yaml:1 feature_map is missing `lib/feature_map.dart`',
      'packages/feature_map/pubspec.yaml:1 feature_map is missing `lib/di/configure_dependencies.dart`',
      'packages/feature_map/pubspec.yaml:1 feature_map is missing `lib/l10n/map_en.arb`',
      'packages/feature_map/pubspec.yaml:1 feature_map is missing `lib/l10n/map_bn.arb`',
      'packages/feature_map/pubspec.yaml:1 feature_map is missing `lib/src/map_scope.dart`',
    ]);
  });

  test('without a configured feature_anatomy the rule checks nothing', () {
    expect(<String>[
      for (final LintViolation v in LintEngine(<LintRule>[
        FeatureAnatomyRule(),
      ]).run(<String, String>{'packages/feature_deck/pubspec.yaml': 'x'}))
        v.message,
    ], isEmpty);
  });

  test('ignores non-feature packages', () {
    expect(
      FeatureAnatomyRule(config: fixtureLint.featureAnatomy)
          .appliesTo('packages/core/pubspec.yaml'),
      isFalse,
    );
  });
}
