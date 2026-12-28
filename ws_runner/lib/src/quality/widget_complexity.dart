import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/quality/cognitive_complexity.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkWidgetComplexity(QualityContext context) {
  for (final String path in context.targets) {
    for (final AstNode node in context.functions(path)) {
      if (node is MethodDeclaration && node.name.lexeme == 'build') {
        _check(context, path, node, 'build');
      } else if (node is FunctionExpression && _isBuilder(node)) {
        _check(context, path, node, 'builder');
      }
    }
  }
}

void _check(QualityContext context, String path, AstNode node, String name) {
  final int cognitive = cognitiveComplexity(node);
  final _WidgetCounts counts = _WidgetCounts(node);
  node.accept(counts);
  if (cognitive > 10 || counts.deepest > 8 || counts.total > 40) {
    context.report(
      'widget-complexity',
      path,
      node.offset,
      '$name: cognitive complexity $cognitive, ${counts.deepest} nested '
          'widget constructions, ${counts.total} widget constructions',
    );
  }
}

bool _isBuilder(FunctionExpression node) {
  final AstNode parent = node.parent!;
  return parent is NamedArgument && parent.name.lexeme == 'builder';
}

class _WidgetCounts extends RecursiveAstVisitor<void> {
  _WidgetCounts(this.root);

  final AstNode root;
  int total = 0;
  int deepest = 0;
  int _depth = 0;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _visitConstruction(node, () => super.visitInstanceCreationExpression(node));
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    final bool constructor =
        name.isNotEmpty && name[0].toUpperCase() == name[0] ||
        node.target is SimpleIdentifier &&
            (node.target! as SimpleIdentifier).name.isNotEmpty &&
            (node.target! as SimpleIdentifier).name[0].toUpperCase() ==
                (node.target! as SimpleIdentifier).name[0];
    if (constructor) {
      _visitConstruction(node, () => super.visitMethodInvocation(node));
    } else {
      super.visitMethodInvocation(node);
    }
  }

  void _visitConstruction(AstNode node, void Function() visitChildren) {
    total++;
    _depth++;
    if (_depth > deepest) {
      deepest = _depth;
    }
    visitChildren();
    _depth--;
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    if (node == root) {
      super.visitFunctionExpression(node);
    }
  }
}
