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
    for (final TopLevelVariableDeclaration d
        in unit!.declarations.whereType<TopLevelVariableDeclaration>())
      if (d.variables.isConst || d.variables.isFinal)
        for (final VariableDeclaration v in d.variables.variables)
          if (!_kName.hasMatch(v.name.lexeme))
            at(
              path,
              unit,
              v,
              'top-level ${d.variables.isConst ? 'const' : 'final'} '
              '`${v.name.lexeme}` needs a k prefix: '
              '`${_suggest(v.name.lexeme)}`',
            ),
  ];
}

String _suggest(String name) {
  final bool private = name.startsWith('_');
  final String bare = private ? name.substring(1) : name;
  final String upper = bare.isEmpty
      ? bare
      : '${bare[0].toUpperCase()}${bare.substring(1)}';
  return '${private ? '_' : ''}k$upper';
}
