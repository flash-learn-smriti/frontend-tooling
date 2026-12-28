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
  int score = 0;
  int nesting = 0;

  void visit(AstNode node) {
    if (node is FunctionDeclaration ||
        node is FunctionExpression ||
        node is MethodDeclaration ||
        node is ConstructorDeclaration) {
      return;
    }

    if (node is IfStatement) {
      score += 1 + nesting;
      visit(node.expression);
      nesting++;
      visit(node.thenStatement);
      nesting--;
      final Statement? elseStatement = node.elseStatement;
      if (elseStatement != null) {
        if (elseStatement is IfStatement) {
          visit(elseStatement);
        } else {
          score++;
          nesting++;
          visit(elseStatement);
          nesting--;
        }
      }
      return;
    }

    if (node is ForStatement ||
        node is ForElement ||
        node is WhileStatement ||
        node is DoStatement) {
      score += 1 + nesting;
      nesting++;
      for (final AstNode child in node.childEntities.whereType<AstNode>()) {
        visit(child);
      }
      nesting--;
      return;
    }

    if (node is SwitchStatement || node is SwitchExpression) {
      score += 1 + nesting;
      nesting++;
      for (final AstNode child in node.childEntities.whereType<AstNode>()) {
        visit(child);
      }
      nesting--;
      return;
    }

    if (node is CatchClause) {
      score += 1 + nesting;
      nesting++;
      visit(node.body);
      nesting--;
      return;
    }
    if (node is ConditionalExpression) {
      score += 1 + nesting;
      visit(node.condition);
      nesting++;
      visit(node.thenExpression);
      visit(node.elseExpression);
      nesting--;
      return;
    }
    if (node is BinaryExpression &&
        (node.operator.lexeme == '&&' || node.operator.lexeme == '||')) {
      final AstNode? parent = node.parent;
      if (parent is! BinaryExpression ||
          (parent.operator.lexeme != '&&' && parent.operator.lexeme != '||')) {
        final List<String> operators = <String>[];
        void collect(AstNode expression) {
          if (expression is BinaryExpression &&
              (expression.operator.lexeme == '&&' ||
                  expression.operator.lexeme == '||')) {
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
        return;
      }
      return;
    }

    for (final AstNode child in node.childEntities.whereType<AstNode>()) {
      visit(child);
    }
  }

  if (function is FunctionDeclaration) {
    visit(function.functionExpression.body);
  } else if (function is MethodDeclaration) {
    visit(function.body);
  } else if (function is ConstructorDeclaration) {
    visit(function.body);
  } else if (function is FunctionExpression) {
    visit(function.body);
  }
  return score;
}
