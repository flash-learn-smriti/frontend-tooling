import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const Set<String> _raw = <String>{'Exception', 'StateError'};

/// `smriti/raw-exception`: no `throw Exception(` or `throw StateError(` in an
/// app's or a package's `lib/` (test helper packages aside); throw a typed exception that maps to a
/// `Failure`.
class RawExceptionRule extends AstLintRule {
  // ignore: prefer_initializing_formals
  RawExceptionRule({List<String> exempt = const <String>[]}) : _exempt = exempt;

  final List<String> _exempt;
  @override
  String get id => 'smriti/raw-exception';

  @override
  String get guide => 'docs/guides/error_handling.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/raw-exception',
    'throw Exception(',
    'throw StateError(',
  ];

  @override
  bool appliesTo(String path) =>
      isAppLibSource(path) &&
      !_exempt.any((String dir) => path.startsWith('$dir/'));

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('throw')) {
      return const <LintViolation>[];
    }
    final _Throws v = _Throws();
    unit!.accept(v);
    return <LintViolation>[
      for (final (AstNode node, String name) in v.found)
        at(
          path,
          unit,
          node,
          '`throw $name(`; throw a typed exception that maps to a `Failure`',
        ),
    ];
  }
}

class _Throws extends RecursiveAstVisitor<void> {
  final List<(AstNode, String)> found = <(AstNode, String)>[];

  @override
  void visitThrowExpression(ThrowExpression node) {
    final String? name = uiCallee(node.expression);
    if (_raw.contains(name)) {
      found.add((node, name!));
    }
    super.visitThrowExpression(node);
  }
}
