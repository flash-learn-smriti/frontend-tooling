import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ws_runner/src/quality/context.dart';

// quality-ignore: cohesion — the four empty visit overrides are how RecursiveAstVisitor keeps nested functions out of the count
// quality-ignore: dependency-fan-out — its dependencies are the AST node types whose decision points it counts

void checkCyclomaticComplexity(QualityContext context) {
  const int limit = 10;
  for (final String path in context.targets) {
    for (final AstNode function in context.functions(path)) {
      final int complexity = cyclomaticComplexity(function);
      if (complexity > limit) {
        context.report(
          'cyclomatic-complexity',
          path,
          function.offset,
          '${_functionName(function)} has cyclomatic complexity $complexity (> $limit)',
        );
      }
    }
  }
}

int cyclomaticComplexity(AstNode node) {
  final _ComplexityVisitor visitor = _ComplexityVisitor();
  final AstNode? body = switch (node) {
    FunctionDeclaration declaration => declaration.functionExpression.body,
    MethodDeclaration declaration => declaration.body,
    ConstructorDeclaration declaration => declaration.body,
    FunctionExpression expression => expression.body,
    FunctionBody functionBody => functionBody,
    _ => null,
  };
  body?.accept(visitor);
  return 1 + visitor.decisions;
}

String _functionName(AstNode node) => switch (node) {
  FunctionDeclaration declaration => declaration.name.lexeme,
  MethodDeclaration declaration => declaration.name.lexeme,
  ConstructorDeclaration declaration =>
    declaration.name?.lexeme ?? '<constructor>',
  FunctionExpression() => '<closure>',
  _ => '<function>',
};

class _ComplexityVisitor extends RecursiveAstVisitor<void> {
  int decisions = 0;

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {}

  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitMethodDeclaration(MethodDeclaration node) {}

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {}

  @override
  void visitIfStatement(IfStatement node) {
    decisions++;
    super.visitIfStatement(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    decisions++;
    super.visitForStatement(node);
  }

  @override
  void visitForElement(ForElement node) {
    decisions++;
    super.visitForElement(node);
  }

  @override
  void visitIfElement(IfElement node) {
    decisions++;
    super.visitIfElement(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    decisions++;
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    decisions++;
    super.visitDoStatement(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    decisions++;
    super.visitConditionalExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (node.operator.lexeme == '&&' || node.operator.lexeme == '||') {
      decisions++;
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    decisions++;
    super.visitCatchClause(node);
  }

  @override
  void visitWhenClause(WhenClause node) {
    decisions++;
    super.visitWhenClause(node);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    decisions += node.members
        .whereType<SwitchPatternCase>()
        .where(
          (SwitchPatternCase item) => !_isDefaultPattern(item.guardedPattern),
        )
        .length;
    super.visitSwitchStatement(node);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    final NodeList<SwitchExpressionCase> arms = node.cases;
    if (!_simpleEnumMapping(arms)) {
      decisions += arms
          .where(
            (SwitchExpressionCase item) =>
                !_isDefaultPattern(item.guardedPattern),
          )
          .length;
    }
    super.visitSwitchExpression(node);
  }

  bool _isDefaultPattern(GuardedPattern guarded) =>
      guarded.whenClause == null && _isUntypedWildcard(guarded.pattern);

  bool _isUntypedWildcard(DartPattern pattern) =>
      pattern is WildcardPattern && pattern.type == null;

  bool _simpleEnumMapping(List<SwitchExpressionCase> cases) {
    if (cases.length < 2) {
      return false;
    }
    String? prefix;
    for (final SwitchExpressionCase item in cases) {
      final GuardedPattern guarded = item.guardedPattern;
      final DartPattern pattern = guarded.pattern;
      if (guarded.whenClause != null ||
          item.expression is! IntegerLiteral ||
          pattern is! ConstantPattern ||
          pattern.expression is! PrefixedIdentifier) {
        return false;
      }
      final String current =
          (pattern.expression as PrefixedIdentifier).prefix.name;
      if (prefix != null && prefix != current) {
        return false;
      }
      prefix = current;
    }
    return true;
  }
}
