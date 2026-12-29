import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/quality/context.dart';

void checkNestingDepth(QualityContext context) {
  for (final String path in context.targets) {
    for (final AstNode callable in context.functions(path)) {
      final AstNode? body = _bodyOf(callable);
      if (body == null) {
        continue;
      }
      final _NestingScan scan = _NestingScan()..visit(body, 0);
      if (scan.maxDepth > 3 && scan.deepest.isNotEmpty) {
        final AstNode node = scan.deepest.first;
        context.report(
          'nesting-depth',
          path,
          node.offset,
          'Control nesting depth ${scan.maxDepth} (more than 3)',
        );
      }
    }
  }
}

AstNode? _bodyOf(AstNode callable) => switch (callable) {
  FunctionDeclaration() => callable.functionExpression.body,
  FunctionExpression() => callable.body,
  MethodDeclaration() => callable.body,
  ConstructorDeclaration() => callable.body,
  _ => null,
};

class _NestingScan {
  int maxDepth = 0;
  final List<AstNode> deepest = <AstNode>[];

  void visit(AstNode node, int depth) {
    if (node is FunctionExpression) {
      return;
    }
    final bool control = _isControl(node);
    final int nextDepth = depth + (control ? 1 : 0);
    if (control) {
      _record(node, nextDepth);
    }
    _visitChildren(node, depth, nextDepth);
  }

  void _record(AstNode node, int depth) {
    if (depth > maxDepth) {
      maxDepth = depth;
      deepest
        ..clear()
        ..add(node);
    } else if (depth == maxDepth) {
      deepest.add(node);
    }
  }

  void _visitChildren(AstNode node, int depth, int nextDepth) {
    switch (node) {
      case TryStatement():
        _visitAll(<AstNode?>[
          node.body,
          ...node.catchClauses,
          node.finallyBlock,
        ], nextDepth);
      case IfElement():
        _visitAll(<AstNode?>[
          node.expression,
          node.caseClause,
          node.thenElement,
        ], nextDepth);
        final CollectionElement? otherwise = node.elseElement;
        _visitOptional(otherwise, otherwise is IfElement ? depth : nextDepth);
      case IfStatement():
        _visitAll(<AstNode?>[
          node.expression,
          node.caseClause,
          node.thenStatement,
        ], nextDepth);
        final Statement? otherwise = node.elseStatement;
        _visitOptional(otherwise, otherwise is IfStatement ? depth : nextDepth);
      default:
        _visitAll(node.childEntities.whereType<AstNode>(), nextDepth);
    }
  }

  void _visitAll(Iterable<AstNode?> nodes, int depth) {
    for (final AstNode? node in nodes) {
      _visitOptional(node, depth);
    }
  }

  void _visitOptional(AstNode? node, int depth) {
    if (node != null) {
      visit(node, depth);
    }
  }
}

bool _isControl(AstNode node) => switch (node) {
  IfStatement() ||
  IfElement() ||
  ForStatement() ||
  ForElement() ||
  WhileStatement() ||
  DoStatement() ||
  SwitchStatement() ||
  SwitchExpression() ||
  TryStatement() ||
  CatchClause() ||
  ConditionalExpression() => true,
  _ => false,
};
