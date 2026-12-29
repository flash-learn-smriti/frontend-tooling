import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/quality/context.dart';

void checkNestingDepth(QualityContext context) {
  for (final String path in context.targets) {
    for (final AstNode callable in context.functions(path)) {
      final AstNode? body = switch (callable) {
        FunctionDeclaration() => callable.functionExpression.body,
        FunctionExpression() => callable.body,
        MethodDeclaration() => callable.body,
        ConstructorDeclaration() => callable.body,
        _ => null,
      };
      if (body == null) {
        continue;
      }
      final List<AstNode> deepest = <AstNode>[];
      int maxDepth = 0;
      void visit(AstNode node, int depth) {
        if (node is FunctionExpression) {
          return;
        }
        final bool control = _isControl(node);
        final int nextDepth = depth + (control ? 1 : 0);
        if (control && nextDepth > maxDepth) {
          maxDepth = nextDepth;
          deepest
            ..clear()
            ..add(node);
        } else if (control && nextDepth == maxDepth) {
          deepest.add(node);
        }
        if (node is TryStatement) {
          visit(node.body, nextDepth);
          for (final CatchClause clause in node.catchClauses) {
            visit(clause, nextDepth);
          }
          final Block? finallyBlock = node.finallyBlock;
          if (finallyBlock != null) {
            visit(finallyBlock, nextDepth);
          }
          return;
        }
        if (node is IfElement) {
          visit(node.expression, nextDepth);
          final CaseClause? caseClause = node.caseClause;
          if (caseClause != null) {
            visit(caseClause, nextDepth);
          }
          visit(node.thenElement, nextDepth);
          final CollectionElement? otherwise = node.elseElement;
          if (otherwise != null) {
            visit(otherwise, otherwise is IfElement ? depth : nextDepth);
          }
          return;
        }
        if (node is IfStatement) {
          visit(node.expression, nextDepth);
          final CaseClause? caseClause = node.caseClause;
          if (caseClause != null) {
            visit(caseClause, nextDepth);
          }
          visit(node.thenStatement, nextDepth);
          final Statement? otherwise = node.elseStatement;
          if (otherwise != null) {
            visit(otherwise, otherwise is IfStatement ? depth : nextDepth);
          }
          return;
        }
        for (final AstNode child in node.childEntities.whereType<AstNode>()) {
          visit(child, nextDepth);
        }
      }

      visit(body, 0);
      if (maxDepth > 3 && deepest.isNotEmpty) {
        final AstNode node = deepest.first;
        context.report(
          'nesting-depth',
          path,
          node.offset,
          'Control nesting depth $maxDepth (more than 3)',
        );
      }
    }
  }
}

bool _isControl(AstNode node) =>
    node is IfStatement ||
    node is IfElement ||
    node is ForStatement ||
    node is ForElement ||
    node is WhileStatement ||
    node is DoStatement ||
    node is SwitchStatement ||
    node is SwitchExpression ||
    node is TryStatement ||
    node is CatchClause ||
    node is ConditionalExpression;
