import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/fallback_coverage.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

typedef FallbackHit = ({String type, String path, int line});

/// Matches found by the analysis: `missing` any()/captureAny() types without
/// a registration, `dead` registrations no matcher uses.
typedef FallbackFindings = ({
  List<FallbackHit> missing,
  List<FallbackHit> dead,
});

final RegExp _packageTests = RegExp('^((?:apps|packages)/[^/]+)/test/');

final RegExp _matcherMention = RegExp(r'\b(any|captureAny)\b');

const FallbackFindings _none = (
  missing: <FallbackHit>[],
  dead: <FallbackHit>[],
);

/// `smriti/fallback-coverage`: every type a test's any()/captureAny() matches
/// has a `registerFallbackValue` in the package's test/flutter_test_config.dart
/// (an error), and every registration is matched by some test (a warning).
class FallbackCoverageRule extends TestLintRule {
  FallbackCoverageRule({this.analyze});

  /// Findings from the sources alone, when the analyzer is not needed.
  final FallbackFindings Function(Map<String, String>)? analyze;

  FallbackFindings _resolved = _none;
  FallbackFindings _findings = _none;

  @override
  String get id => 'smriti/fallback-coverage';

  @override
  List<String> get covers => const <String>[
    'smriti/fallback-coverage',
    'registerFallbackValue',
  ];

  @override
  bool get needsUnit => false;

  @override
  bool get crossFile => true;

  @override
  bool mayReport(String path, String source) =>
      _isConfig(path) || _matcherMention.hasMatch(source);

  @override
  Future<void> resolve(
    String root,
    Set<String> targets,
    Map<String, String> sources,
  ) async {
    if (analyze != null) {
      return;
    }
    final Set<String> configs = <String>{
      for (final String t in targets)
        if (_isConfig(t)) _packageOf(t)!,
    };
    final Map<String, List<String>> byPackage = <String, List<String>>{};
    for (final String t in targets) {
      if (_packageOf(t) case final String pkg
          when mayReport(t, sources[t] ?? '')) {
        byPackage.putIfAbsent(pkg, () => <String>[]);
      }
    }
    for (final String pkg in byPackage.keys) {
      final Iterable<String> candidates = configs.contains(pkg)
          ? sources.keys
          : targets;
      byPackage[pkg] = <String>[
        for (final String path in candidates)
          if (_packageOf(path) == pkg &&
              _matcherMention.hasMatch(sources[path] ?? ''))
            path,
      ];
    }
    final List<FallbackHit> missing = <FallbackHit>[];
    final List<FallbackHit> dead = <FallbackHit>[];
    for (final MapEntry<String, List<String>>(
          key: String pkg,
          value: List<String> files,
        )
        in byPackage.entries) {
      final FallbackCoverage c = await checkFallbackCoverage(
        cacheRoot: root,
        packageRoot: p.join(root, pkg),
        testFiles: <String>[
          for (final String path in files) p.join(root, path),
        ],
      );
      for (final FallbackViolation v in c.violations) {
        missing.add((
          type: v.type,
          path: rootRelative(root, v.file) ?? v.file,
          line: v.line,
        ));
      }
      for (final String type in c.dead) {
        dead.add((
          type: type,
          path: '$pkg/$fallbackConfigPath',
          line: c.registeredAt[type]!,
        ));
      }
    }
    _resolved = (missing: missing, dead: dead);
  }

  @override
  void prepare(Map<String, String> sources) {
    _findings = analyze?.call(sources) ?? _resolved;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final FallbackHit h in _findings.missing)
      if (h.path == path)
        violation(
          path,
          h.line,
          '${h.type} is matched by any()/captureAny() but has no fallback; add '
          "a registerFallbackValue(<${h.type} value>) to the package's "
          'test/flutter_test_config.dart',
        ),
    for (final FallbackHit h in _findings.dead)
      if (h.path == path)
        violation(
          path,
          h.line,
          'registerFallbackValue of ${h.type} matches no any() or captureAny() '
          "in the package's tests; remove it",
          severity: LintSeverity.warning,
        ),
  ];
}

String? _packageOf(String path) => _packageTests.firstMatch(path)?.group(1);

bool _isConfig(String path) {
  final String? pkg = _packageOf(path);
  return pkg != null && path == '$pkg/$fallbackConfigPath';
}
