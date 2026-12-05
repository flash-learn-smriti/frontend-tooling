import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:yaml/yaml.dart';

const List<String> _sections = <String>['dependencies', 'dev_dependencies'];

final RegExp _keyLine = RegExp(r'^  ([A-Za-z0-9_]+)\s*:');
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
    final Object? deps = doc[section];
    final int start = lines.indexOf('$section:');
    if (deps is! YamlMap || start < 0) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (int i = start + 1; i < lines.length; i++) {
      final String line = lines[i];
      if (line.isNotEmpty && !line.startsWith(' ') && !line.startsWith('#')) {
        break;
      }
      final RegExpMatch? m = _keyLine.firstMatch(line);
      if (m == null) {
        continue;
      }
      final String name = m.group(1)!;
      final Object? value = deps[name];
      if (value == null ||
          value is YamlMap ||
          value is YamlList ||
          '$value'.startsWith('^') ||
          (i > 0 && _allowComment.hasMatch(lines[i - 1]))) {
        continue;
      }
      out.add(
        violation(
          path,
          i + 1,
          '`$name: $value` needs a caret constraint (`^x.y.z`)',
        ),
      );
    }
    return out;
  }
}
