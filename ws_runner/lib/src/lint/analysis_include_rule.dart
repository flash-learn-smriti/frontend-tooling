import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:yaml/yaml.dart';

const String _optionsFile = 'analysis_options.yaml';
final RegExp _includeLine = RegExp(r'^include\s*:', multiLine: true);

/// `smriti/analysis-include`: every workspace member's `analysis_options.yaml`
/// includes the root one and nothing else, so the root rules apply everywhere.
/// It may add to them; it may not swap them for another rule set. Members
/// the host lists under `lint.analysis_include.exempt` carry their own.
class AnalysisIncludeRule extends LintRule {
  AnalysisIncludeRule({List<String> exempt = const <String>[]})
    : _selfContained = exempt,
      super(
        id: 'smriti/analysis-include',
        guide: 'docs/guides/code_style.md#Enforced by the analyzer',
        covers: const <String>[
          'smriti/analysis-include',
          'include only the root config',
        ],
      );

  final List<String> _selfContained;

  @override
  bool appliesTo(String path) =>
      p.posix.basename(path) == _optionsFile &&
      path != _optionsFile &&
      !_selfContained.contains(p.posix.dirname(path));

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String root = p.posix.relative(
      _optionsFile,
      from: p.posix.dirname(path),
    );
    final RegExpMatch? at = _includeLine.firstMatch(source);
    final int line = at == null
        ? 1
        : '\n'.allMatches(source.substring(0, at.start)).length + 1;

    final (String? error, List<String> includes) = _includesIn(source);
    if (error != null) {
      return <LintViolation>[violation(path, 1, 'not valid YAML: $error')];
    }
    if (includes.isEmpty) {
      return <LintViolation>[
        violation(path, line, 'add `include: $root` to apply the root rules'),
      ];
    }
    return <LintViolation>[
      for (final String i in includes)
        if (p.posix.normalize(p.posix.join(p.posix.dirname(path), i)) !=
            _optionsFile)
          violation(
            path,
            line,
            'includes `$i`; include only the root config: `include: $root`',
          ),
    ];
  }
}

(String?, List<String>) _includesIn(String source) {
  final Object? include;
  try {
    final Object? doc = loadYaml(source);
    include = doc is YamlMap ? doc['include'] : null;
  } on YamlException catch (e) {
    return (e.message, const <String>[]);
  }
  final List<String> includes = switch (include) {
    final String s => <String>[s],
    final YamlList l => <String>[for (final Object? e in l) '$e'],
    _ => <String>[],
  };
  return (null, includes);
}
