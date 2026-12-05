import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _feature = RegExp('^packages/(feature_([a-z0-9_]+))/');
final RegExp _scopeConst = RegExp(r"^const\s+String\s+\w+\s*=\s*'[^']*';\s*$");

/// The files every `packages/feature_<x>/` holds, relative to it.
List<String> featureAnatomy(String package, String feature) => <String>[
  'AGENTS.md',
  'analysis_options.yaml',
  'lib/$package.dart',
  'lib/di/configure_dependencies.dart',
  'lib/l10n/${feature}_en.arb',
  'lib/l10n/${feature}_bn.arb',
  'lib/src/${feature}_scope.dart',
];

/// `smriti/feature-anatomy`: every `packages/feature_<x>/` has its barrel,
/// DI entry, `<x>_en.arb` and `<x>_bn.arb`, `lib/src/<x>_scope.dart` holding
/// one top-level `const String`, an `AGENTS.md` and an
/// `analysis_options.yaml`. Missing files report on its `pubspec.yaml`.
class FeatureAnatomyRule extends LintRule {
  Map<String, List<LintViolation>> _byPath =
      const <String, List<LintViolation>>{};

  @override
  String get id => 'smriti/feature-anatomy';

  @override
  String get guide => 'docs/guides/architecture.md#Feature package anatomy';

  @override
  List<String> get covers => const <String>[
    'smriti/feature-anatomy',
    'configure_dependencies.dart',
    '_scope.dart',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => _feature.hasMatch(path);

  @override
  void prepare(Map<String, String> sources) {
    _byPath = <String, List<LintViolation>>{};
    final Map<String, String> features = <String, String>{
      for (final String path in sources.keys)
        if (_feature.firstMatch(path) case final RegExpMatch m)
          m.group(1)!: m.group(2)!,
    };
    for (final MapEntry<String, String>(key: String pkg, value: String x)
        in features.entries) {
      final String base = 'packages/$pkg';
      final String anchor = '$base/pubspec.yaml';
      for (final String f in featureAnatomy(pkg, x)) {
        if (!sources.containsKey('$base/$f')) {
          (_byPath[anchor] ??= <LintViolation>[]).add(
            violation(anchor, 1, '$pkg is missing `$f`'),
          );
        }
      }
      final String scope = '$base/lib/src/${x}_scope.dart';
      final String? src = sources[scope];
      if (src != null) {
        final List<String> lines = <String>[
          for (final String l in src.split('\n'))
            if (l.trim().isNotEmpty) l,
        ];
        if (lines.length != 1 || !_scopeConst.hasMatch(lines.single)) {
          (_byPath[scope] ??= <LintViolation>[]).add(
            violation(
              scope,
              1,
              "holds exactly one top-level `const String scopeName = '…';`",
            ),
          );
        }
      }
    }
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => _byPath[path] ?? const <LintViolation>[];
}
