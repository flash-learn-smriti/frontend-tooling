import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

final RegExp _kName = RegExp('^_?k[A-Z0-9]');

/// `smriti/test-constants`: a top-level `const` or `final` in a test file is
/// named with a `k` prefix.
class TestConstantsRule extends TestLintRule {
  @override
  String get id => 'smriti/test-constants';
  @override
  List<String> get covers => const <String>[
    'smriti/test-constants',
    'k prefix',
  ];

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final TopLevelVariableDeclaration d in _constOrFinal(unit!))
      for (final VariableDeclaration v in d.variables.variables)
        if (!_kName.hasMatch(v.name.lexeme)) at(path, unit, v, _message(d, v)),
  ];
}

Iterable<TopLevelVariableDeclaration> _constOrFinal(CompilationUnit unit) =>
    unit.declarations.whereType<TopLevelVariableDeclaration>().where(
      (TopLevelVariableDeclaration d) =>
          d.variables.isConst || d.variables.isFinal,
    );

String _message(TopLevelVariableDeclaration d, VariableDeclaration v) {
  final String name = v.name.lexeme;
  final String kind = d.variables.isConst ? 'const' : 'final';
  return 'top-level $kind `$name` needs a k prefix: `${_suggest(name)}`';
}

String _suggest(String name) {
  final bool private = name.startsWith('_');
  final String bare = private ? name.substring(1) : name;
  final String upper = bare.isEmpty
      ? bare
      : '${bare[0].toUpperCase()}${bare.substring(1)}';
  return '${private ? '_' : ''}k$upper';
}
