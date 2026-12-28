import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkComputationalIsolation(QualityContext context) {
  for (final String path in context.targets) {
    for (final AstNode function in context.functions(path)) {
      AstNode? body;
      if (function is FunctionDeclaration) {
        body = function.functionExpression.body;
      } else if (function is MethodDeclaration) {
        body = function.body;
      } else if (function is ConstructorDeclaration) {
        body = function.body;
      } else if (function is FunctionExpression) {
        body = function.body;
      }
      if (body == null) {
        continue;
      }
      int loops = 0;
      int collectionWork = 0;
      int effects = 0;
      void visit(AstNode node) {
        if (node != body &&
            (node is FunctionExpression ||
                node is FunctionDeclaration ||
                node is MethodDeclaration)) {
          return;
        }
        if (node is ForStatement ||
            node is ForEachParts ||
            node is WhileStatement ||
            node is DoStatement) {
          loops++;
        }
        if (node is MethodInvocation) {
          final String name = node.methodName.name;
          if (<String>{
            'map',
            'where',
            'fold',
            'reduce',
            'sort',
            'toList',
            'toSet',
            'expand',
            'forEach',
          }.contains(name)) {
            collectionWork++;
          }
          if (_isEffectCall(name) && !_isLocalBufferWrite(node)) {
            effects++;
          }
        }
        for (final AstNode child in node.childEntities.whereType<AstNode>()) {
          visit(child);
        }
      }

      visit(body);
      final bool substantial =
          loops >= 2 ||
          loops >= 1 && collectionWork >= 1 ||
          collectionWork >= 2;
      if (substantial && effects > 0) {
        final String name = function is FunctionDeclaration
            ? function.name.lexeme
            : function is MethodDeclaration
            ? function.name.lexeme
            : function is ConstructorDeclaration
            ? function.toSource().split('(').first
            : '<closure>';
        context.report(
          'computational-isolation',
          path,
          function.offset,
          '$name mixes substantial computation with external effects',
        );
      }
    }
  }
}

bool _isLocalBufferWrite(MethodInvocation invocation) {
  if (invocation.methodName.name != 'write' ||
      invocation.target is! SimpleIdentifier) {
    return false;
  }
  final String target = (invocation.target! as SimpleIdentifier).name;
  if (target == 'buffer') {
    return true;
  }
  AstNode? body = invocation;
  while (body != null &&
      body is! FunctionDeclaration &&
      body is! MethodDeclaration &&
      body is! ConstructorDeclaration &&
      body is! FunctionExpression) {
    body = body.parent;
  }
  if (body == null) {
    return false;
  }
  bool found = false;
  void visit(AstNode node) {
    if (node != body && node is FunctionExpression) {
      return;
    }
    if (node is VariableDeclaration && node.name.lexeme == target) {
      final Expression? initializer = node.initializer;
      if (initializer is InstanceCreationExpression &&
          initializer.constructorName.type.name.lexeme == 'StringBuffer') {
        found = true;
      }
    }
    for (final AstNode child in node.childEntities.whereType<AstNode>()) {
      visit(child);
    }
  }

  visit(body);
  return found;
}

bool _isEffectCall(String name) =>
    name.startsWith('save') ||
    name.startsWith('write') ||
    name.startsWith('read') ||
    name.startsWith('fetch') ||
    name == 'get' ||
    name.startsWith('load') ||
    name.startsWith('post') ||
    name.startsWith('put') ||
    name.startsWith('delete') ||
    name == 'setState' ||
    name == 'emit' ||
    name == 'send' ||
    name == 'listen';
