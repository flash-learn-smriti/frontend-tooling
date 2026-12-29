import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ws_runner/src/quality/context.dart';

// quality-ignore: dependency-fan-out — the visitor's dependencies are the condition-bearing AST node types it overrides

void checkBooleanComplexity(QualityContext context) {
  for (final String path in context.targets) {
    context.unit(path).accept(_BooleanConditionVisitor(path, context));
  }
}

class _BooleanConditionVisitor extends RecursiveAstVisitor<void> {
  _BooleanConditionVisitor(this.path, this.context);

  final String path;
  final QualityContext context;

  void _check(AstNode condition) {
    final _LogicalOperatorCounter counter = _LogicalOperatorCounter();
    condition.accept(counter);
    if (counter.count > 3) {
      context.report(
        'boolean-complexity',
        path,
        condition.offset,
        'Condition has ${counter.count} logical operators (limit 3)',
      );
    }
  }

  @override
  void visitIfStatement(IfStatement node) {
    _check(node.expression);
    super.visitIfStatement(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    _check(node.condition);
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    _check(node.condition);
    super.visitDoStatement(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    final ForLoopParts parts = node.forLoopParts;
    if (parts is ForPartsWithExpression) {
      final Expression? condition = parts.condition;
      if (condition != null) {
        _check(condition);
      }
    }
    super.visitForStatement(node);
  }

  @override
  void visitAssertStatement(AssertStatement node) {
    _check(node.condition);
    super.visitAssertStatement(node);
  }

  @override
  void visitAssertInitializer(AssertInitializer node) {
    _check(node.condition);
    super.visitAssertInitializer(node);
  }

  @override
  void visitIfElement(IfElement node) {
    _check(node.expression);
    super.visitIfElement(node);
  }

  @override
  void visitForElement(ForElement node) {
    final ForLoopParts parts = node.forLoopParts;
    if (parts is ForPartsWithExpression) {
      final Expression? condition = parts.condition;
      if (condition != null) {
        _check(condition);
      }
    }
    super.visitForElement(node);
  }

  @override
  void visitWhenClause(WhenClause node) {
    _check(node.expression);
    super.visitWhenClause(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    _check(node.condition);
    super.visitConditionalExpression(node);
  }
}

class _LogicalOperatorCounter extends RecursiveAstVisitor<void> {
  int count = 0;

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (node.operator.lexeme == '&&' || node.operator.lexeme == '||') {
      count++;
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
