import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _scopeConst = RegExp(r"^const\s+String\s+\w+\s*=\s*'[^']*';\s*$");

/// The files a feature package holds, relative to it: [files] with
/// `{package}` and `{feature}` filled in.
List<String> featureAnatomy(
  List<String> files,
  String package,
  String feature,
) => <String>[
  for (final String f in files)
    f.replaceAll('{package}', package).replaceAll('{feature}', feature),
];

/// `smriti/feature-anatomy`: every feature package matching the host's glob
/// holds the configured files (its barrel, DI entry, ARBs, an `AGENTS.md`...)
/// and a scope file holding one top-level `const String`. Missing files
/// report on its `pubspec.yaml`. Off when the host sets no
/// `lint.feature_anatomy`.
class FeatureAnatomyRule extends LintRule {
  FeatureAnatomyRule({FeatureAnatomyConfig? config})
    : _config = config,
      _feature = config == null ? null : _patternOf(config.glob);

  final FeatureAnatomyConfig? _config;
  final RegExp? _feature;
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
  bool appliesTo(String path) => _feature?.hasMatch(path) ?? false;

  @override
  void prepare(Map<String, String> sources) {
    _byPath = <String, List<LintViolation>>{};
    final FeatureAnatomyConfig? config = _config;
    final RegExp? pattern = _feature;
    if (config == null || pattern == null) {
      return;
    }
    final String dir = config.glob.substring(
      0,
      config.glob.lastIndexOf('/') + 1,
    );
    final Map<String, String> features = <String, String>{
      for (final String path in sources.keys)
        if (pattern.firstMatch(path) case final RegExpMatch m)
          m.group(1)!: m.group(2)!,
    };
    for (final MapEntry<String, String>(key: String pkg, value: String x)
        in features.entries) {
      final String base = '$dir$pkg';
      _checkRequiredFiles(config, sources, base, pkg, x);
      _checkScopeFile(config, sources, base, pkg, x);
    }
  }

  void _checkRequiredFiles(
    FeatureAnatomyConfig config,
    Map<String, String> sources,
    String base,
    String pkg,
    String x,
  ) {
    final String anchor = '$base/pubspec.yaml';
    for (final String f in featureAnatomy(config.requiredFiles, pkg, x)) {
      if (!sources.containsKey('$base/$f')) {
        (_byPath[anchor] ??= <LintViolation>[]).add(
          violation(anchor, 1, '$pkg is missing `$f`'),
        );
      }
    }
  }

  void _checkScopeFile(
    FeatureAnatomyConfig config,
    Map<String, String> sources,
    String base,
    String pkg,
    String x,
  ) {
    final String scope =
        '$base/${config.scopeFile.replaceAll('{package}', pkg).replaceAll('{feature}', x)}';
    final String? src = sources[scope];
    if (src == null || _holdsOneScopeConst(src)) {
      return;
    }
    (_byPath[scope] ??= <LintViolation>[]).add(
      violation(
        scope,
        1,
        "holds exactly one top-level `const String scopeName = '…';`",
      ),
    );
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => _byPath[path] ?? const <LintViolation>[];
}

bool _holdsOneScopeConst(String src) {
  final List<String> lines = <String>[
    for (final String l in src.split('\n'))
      if (l.trim().isNotEmpty) l,
  ];
  return lines.length == 1 && _scopeConst.hasMatch(lines.single);
}

RegExp _patternOf(String glob) {
  final int slash = glob.lastIndexOf('/');
  final String dir = glob.substring(0, slash + 1);
  final String name = glob.substring(slash + 1).replaceAll('*', '');
  return RegExp('^${RegExp.escape(dir)}(${RegExp.escape(name)}([a-z0-9_]+))/');
}
