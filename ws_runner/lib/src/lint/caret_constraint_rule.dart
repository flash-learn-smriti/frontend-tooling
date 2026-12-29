import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/pubspec_sections.dart';
import 'package:yaml/yaml.dart';

const List<String> _sections = <String>['dependencies', 'dev_dependencies'];

final RegExp _allowComment = RegExp(
  r'^\s*#\s*lint-allow:\s*smriti/caret-constraint\b',
);

/// `smriti/caret-constraint`: a pubspec dependency pinned without `^`.
class CaretConstraintRule extends LintRule {
  @override
  String get id => 'smriti/caret-constraint';

  @override
  String get guide => 'docs/guides/code_style.md#Versioning';

  @override
  List<String> get covers => const <String>[
    'smriti/caret-constraint',
    'caret constraint',
  ];

  @override
  bool appliesTo(String path) =>
      path.endsWith('/pubspec.yaml') && path != 'pubspec.yaml';

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final Object? doc;
    try {
      doc = loadYaml(source);
    } on YamlException {
      return const <LintViolation>[];
    }
    if (doc is! YamlMap) {
      return const <LintViolation>[];
    }
    final List<String> lines = source.split('\n');
    return <LintViolation>[
      for (final String section in _sections)
        ..._section(path, doc, lines, section),
    ];
  }

  List<LintViolation> _section(
    String path,
    YamlMap doc,
    List<String> lines,
    String section,
  ) {
    final List<PubspecKey> keys =
        pubspecSectionKeys(doc, lines, section) ?? const <PubspecKey>[];
    final List<LintViolation> out = <LintViolation>[];
    for (final PubspecKey key in keys) {
      if (!_isUnpinned(key.value) || _allowedBy(lines, key.line)) {
        continue;
      }
      out.add(
        violation(
          path,
          key.line + 1,
          '`${key.name}: ${key.value}` needs a caret constraint (`^x.y.z`)',
        ),
      );
    }
    return out;
  }

  bool _isUnpinned(Object? value) =>
      value != null &&
      value is! YamlMap &&
      value is! YamlList &&
      !'$value'.startsWith('^');

  bool _allowedBy(List<String> lines, int i) =>
      i > 0 && _allowComment.hasMatch(lines[i - 1]);
}
