import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:yaml/yaml.dart';

final RegExp _goldenTag = RegExp(
  r'''(?:\btags:|@Tags\()\s*(?:<String>)?\[?[^\]\);]*['"]golden['"]''',
);

/// `smriti/golden-config`: a test file tagged `golden` needs its package's
/// `dart_test.yaml` to declare the `golden` tag.
///
/// ponytail: only a tag written as a string literal in a `tags:` argument or
/// a `@Tags` annotation is seen; a tag held in a constant goes unreported.
class GoldenConfigRule extends LintRule {
  Set<String> _declared = const <String>{};

  @override
  String get id => 'smriti/golden-config';

  @override
  String get guide => 'docs/guides/testing.md#Goldens';

  @override
  List<String> get covers => const <String>[
    'smriti/golden-config',
    'does not declare the golden tag',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) =>
      p.posix.basename(path) == 'dart_test.yaml' ||
      (path.endsWith('.dart') && _packageDir(path) != null);

  @override
  bool mayReport(String path, String source) => source.contains('golden');

  @override
  void prepare(Map<String, String> sources) {
    _declared = <String>{
      for (final MapEntry<String, String> e in sources.entries)
        if (p.posix.basename(e.key) == 'dart_test.yaml' &&
            _declaresGolden(e.value))
          e.key,
    };
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String? dir = _packageDir(path);
    if (!source.contains('golden') || dir == null || !path.endsWith('.dart')) {
      return const <LintViolation>[];
    }
    final String config = '$dir/dart_test.yaml';
    if (_declared.contains(config)) {
      return const <LintViolation>[];
    }
    final List<String> lines = source.split('\n');
    for (int i = 0; i < lines.length; i++) {
      if (_goldenTag.hasMatch(lines[i])) {
        return <LintViolation>[
          violation(
            path,
            i + 1,
            'tagged golden but $config does not declare the golden tag',
          ),
        ];
      }
    }
    return const <LintViolation>[];
  }

  static String? _packageDir(String path) {
    if (path.startsWith('tool/')) {
      return null;
    }
    final int at = path.indexOf('/test/');
    return at > 0 ? path.substring(0, at) : null;
  }

  static bool _declaresGolden(String yaml) {
    try {
      final Object? doc = loadYaml(yaml);
      if (doc is! YamlMap) {
        return false;
      }
      final Object? tags = doc['tags'];
      return tags is YamlMap && tags.containsKey('golden');
    } on YamlException {
      return false;
    }
  }
}
