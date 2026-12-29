import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/catch-is-rethrow`: a catch of `Object` that tests the exception
/// with `is` and rethrows; catch the specific type with `on T` instead.
class CatchIsRethrowRule extends AstLintRule {
  const CatchIsRethrowRule()
    : super(
        id: 'smriti/catch-is-rethrow',
        guide: 'docs/guides/error_handling.md#Lint rules',
        covers: const <String>[
          'smriti/catch-is-rethrow',
          'is check and rethrow',
        ],
      );

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('rethrow')) {
      return const <LintViolation>[];
    }
    final _Catches v = _Catches();
    unit!.accept(v);
    return <LintViolation>[
      for (final CatchClause c in v.found)
        at(
          path,
          unit,
          c,
          '`on Object` plus an `is` check and `rethrow`; catch the specific '
          'type with `on T`',
        ),
    ];
  }
}

class _Catches extends RecursiveAstVisitor<void> {
  final List<CatchClause> found = <CatchClause>[];

  @override
  void visitCatchClause(CatchClause node) {
    final String? param = node.exceptionParameter?.name.lexeme;
    final TypeAnnotation? type = node.exceptionType;
    final bool broad = type == null || type.toSource() == 'Object';
    if (broad && param != null) {
      final _Body body = _Body(param);
      node.body.accept(body);
      if (body.rethrows && body.checksParam) {
        found.add(node);
      }
    }
    super.visitCatchClause(node);
  }
}

class _Body extends RecursiveAstVisitor<void> {
  _Body(this.param);

  final String param;
  bool rethrows = false;
  bool checksParam = false;

  @override
  void visitRethrowExpression(RethrowExpression node) {
    rethrows = true;
  }

  @override
  void visitIsExpression(IsExpression node) {
    final Expression e = node.expression;
    if (e is SimpleIdentifier && e.name == param) {
      checksParam = true;
    }
    super.visitIsExpression(node);
  }
}
