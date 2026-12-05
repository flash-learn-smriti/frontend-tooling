import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String base = 'packages/feature_deck';
  Map<String, String> complete() => <String, String>{
    '$base/pubspec.yaml': 'name: feature_deck\n',
    for (final String f in featureAnatomy('feature_deck', 'deck'))
      '$base/$f': f.endsWith('_scope.dart')
          ? "const String scopeName = 'deckScope';\n"
          : '',
  };
  List<String> run(Map<String, String> s) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      FeatureAnatomyRule(),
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

  test('ignores non-feature packages', () {
    expect(
      FeatureAnatomyRule().appliesTo('packages/core/pubspec.yaml'),
      isFalse,
    );
  });
}
