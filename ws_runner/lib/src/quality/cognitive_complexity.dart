import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/quality/context.dart';

void checkCognitiveComplexity(QualityContext context) {
  for (final String path in context.targets) {
    for (final AstNode function in context.functions(path)) {
      final int score = cognitiveComplexity(function);
      if (score > 15) {
        context.report(
          'cognitive-complexity',
          path,
          function.offset + 1,
          'Function ${_name(function)} has cognitive complexity $score (> 15)',
        );
      }
    }
  }
}

String _name(AstNode node) {
  if (node is FunctionDeclaration) {
    return node.name.lexeme;
  }
  if (node is MethodDeclaration) {
    return node.name.lexeme;
  }
  if (node is ConstructorDeclaration) {
    return node.name?.lexeme ?? '<constructor>';
  }
  if (node is FunctionExpression) {
    return '<closure>';
  }
  return '<function>';
}

int cognitiveComplexity(AstNode function) {
  return (_ComplexityCounter()..visit(_functionBody(function))).score;
}

AstNode _functionBody(AstNode function) => switch (function) {
  FunctionDeclaration() => function.functionExpression.body,
  MethodDeclaration() => function.body,
  ConstructorDeclaration() => function.body,
  FunctionExpression() => function.body,
  _ => function,
};

class _ComplexityCounter {
  int score = 0;
  int nesting = 0;

  void visit(AstNode node) {
    if (_isNestedFunction(node)) {
      return;
    }
    if (_visitConditionalBranch(node)) {
      return;
    }
    if (_isLoop(node) || node is SwitchStatement || node is SwitchExpression) {
      _visitNestedChildren(node);
      return;
    }
    if (node is CatchClause) {
      score += 1 + nesting;
      _addNested(() => visit(node.body));
      return;
    }
    if (node is ConditionalExpression) {
      score += 1 + nesting;
      visit(node.condition);
      _addNested(() {
        visit(node.thenExpression);
        visit(node.elseExpression);
      });
      return;
    }
    if (_isLogical(node)) {
      _visitLogicalExpression(node as BinaryExpression);
      return;
    }
    _visitChildren(node);
  }

  bool _isNestedFunction(AstNode node) =>
      node is FunctionDeclaration ||
      node is FunctionExpression ||
      node is MethodDeclaration ||
      node is ConstructorDeclaration;

  bool _visitConditionalBranch(AstNode node) {
    late final Expression expression;
    late final CaseClause? caseClause;
    late final AstNode thenBranch;
    late final AstNode? elseBranch;
    switch (node) {
      case IfStatement(
        expression: final Expression test,
        caseClause: final CaseClause? clause,
        thenStatement: final Statement thenNode,
        elseStatement: final Statement? elseNode,
      ):
        expression = test;
        caseClause = clause;
        thenBranch = thenNode;
        elseBranch = elseNode;
      case IfElement(
        expression: final Expression test,
        caseClause: final CaseClause? clause,
        thenElement: final CollectionElement thenNode,
        elseElement: final CollectionElement? elseNode,
      ):
        expression = test;
        caseClause = clause;
        thenBranch = thenNode;
        elseBranch = elseNode;
      default:
        return false;
    }
    score += 1 + nesting;
    visit(expression);
    if (caseClause != null) {
      visit(caseClause);
    }
    _addNested(() => visit(thenBranch));
    if (elseBranch != null) {
      if (elseBranch is IfStatement || elseBranch is IfElement) {
        visit(elseBranch);
      } else {
        score++;
        final AstNode branch = elseBranch;
        _addNested(() => visit(branch));
      }
    }
    return true;
  }

  bool _isLoop(AstNode node) =>
      node is ForStatement ||
      node is ForElement ||
      node is WhileStatement ||
      node is DoStatement;

  bool _isLogical(AstNode node) =>
      node is BinaryExpression &&
      (node.operator.lexeme == '&&' || node.operator.lexeme == '||');

  void _visitNestedChildren(AstNode node) {
    score += 1 + nesting;
    _addNested(() => _visitChildren(node));
  }

  void _visitChildren(AstNode node) {
    for (final AstNode child in node.childEntities.whereType<AstNode>()) {
      visit(child);
    }
  }

  void _addNested(void Function() action) {
    nesting++;
    action();
    nesting--;
  }

  void _visitLogicalExpression(BinaryExpression node) {
    final AstNode? parent = node.parent;
    if (parent is BinaryExpression && _isLogical(parent)) {
      return;
    }
    final List<String> operators = <String>[];
    void collect(AstNode expression) {
      if (expression is BinaryExpression && _isLogical(expression)) {
        collect(expression.leftOperand);
        operators.add(expression.operator.lexeme);
        collect(expression.rightOperand);
      } else {
        visit(expression);
      }
    }

    collect(node);
    String? previous;
    for (final String operator in operators) {
      if (operator != previous) {
        score++;
      }
      previous = operator;
    }
  }
}
