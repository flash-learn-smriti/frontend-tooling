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
      final _Work work = _Work(body)..visit(body);
      if (work.substantial && work.effects > 0) {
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

bool _isLocalBufferWrite(MethodInvocation invocation) =>
    invocation.methodName.name == 'write' &&
    _locallyConstructedReceiver(invocation, 'StringBuffer');

bool _isLocalMapPutIfAbsent(MethodInvocation invocation) =>
    invocation.methodName.name == 'putIfAbsent' &&
    _locallyConstructedReceiver(invocation, 'Map');

bool _locallyConstructedReceiver(MethodInvocation invocation, String type) {
  final Expression? receiver = invocation.target;
  if (receiver is! SimpleIdentifier) {
    return false;
  }
  final String name = receiver.name;
  for (AstNode? node = invocation; node != null; node = node.parent) {
    if (_hasBinding(node, name)) {
      return false;
    }
    if (node is Block) {
      final VariableDeclaration? declaration = _blockDeclaration(node, name);
      if (declaration != null) {
        return (declaration.isFinal || declaration.isConst) &&
            _hasLocalInitializer(declaration.initializer, type);
      }
    }
    if (node is FunctionBody) {
      return false;
    }
  }
  return false;
}

VariableDeclaration? _blockDeclaration(Block block, String name) {
  VariableDeclaration? result;
  for (final Statement statement in block.statements) {
    if (statement is! VariableDeclarationStatement) {
      continue;
    }
    for (final VariableDeclaration variable in statement.variables.variables) {
      if (variable.name.lexeme == name) {
        result = variable;
      }
    }
  }
  return result;
}

bool _hasBinding(AstNode node, String name) {
  if (node is CatchClause) {
    return node.exceptionParameter?.name.lexeme == name ||
        node.stackTraceParameter?.name.lexeme == name;
  }
  if (node is ForStatement) {
    return _forPartsBind(node.forLoopParts, name);
  }
  if (node is ForElement) {
    return _forPartsBind(node.forLoopParts, name);
  }
  return false;
}

bool _forPartsBind(ForLoopParts parts, String name) {
  if (parts is ForEachPartsWithDeclaration) {
    return parts.loopVariable.name.lexeme == name;
  }
  if (parts is ForEachPartsWithIdentifier) {
    return parts.identifier.name == name;
  }
  if (parts is ForPartsWithDeclarations) {
    return parts.variables.variables.any(
      (VariableDeclaration variable) => variable.name.lexeme == name,
    );
  }
  return false;
}

bool _hasLocalInitializer(Expression? initializer, String type) {
  if (initializer is SetOrMapLiteral && type == 'Map') {
    if (initializer.elements.isEmpty && initializer.typeArguments == null) {
      return true;
    }
    return initializer.elements.any(
          (CollectionElement element) => element is MapLiteralEntry,
        ) ||
        initializer.typeArguments?.arguments.length == 2;
  }
  if (initializer is InstanceCreationExpression) {
    return initializer.constructorName.type.name.lexeme == type;
  }
  if (initializer is MethodInvocation) {
    return initializer.target == null && initializer.methodName.name == type;
  }
  return initializer is FunctionExpressionInvocation &&
      (initializer.function.toSource() == type ||
          initializer.function.toSource().startsWith('$type<'));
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

class _Work {
  _Work(this.body);
  final AstNode body;
  int loops = 0;
  int collectionWork = 0;
  int effects = 0;
  bool get substantial =>
      loops >= 2 || loops >= 1 && collectionWork >= 1 || collectionWork >= 2;

  void visit(AstNode node) {
    if (_nestedFunction(node)) {
      return;
    }
    if (_isLoop(node)) {
      loops++;
    }
    if (node is MethodInvocation) {
      _countInvocation(node);
    }
    for (final AstNode child in node.childEntities.whereType<AstNode>()) {
      visit(child);
    }
  }

  bool _nestedFunction(AstNode node) =>
      node != body &&
      (node is FunctionExpression ||
          node is FunctionDeclaration ||
          node is MethodDeclaration);

  bool _isLoop(AstNode node) =>
      node is ForStatement ||
      node is ForElement ||
      node is WhileStatement ||
      node is DoStatement;

  void _countInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    if (_isCollectionWork(name)) {
      collectionWork++;
    }
    if (_isEffectCall(name) &&
        !_isLocalBufferWrite(node) &&
        !_isLocalMapPutIfAbsent(node)) {
      effects++;
    }
  }
}

bool _isCollectionWork(String name) => <String>{
  'map',
  'where',
  'fold',
  'reduce',
  'sort',
  'toList',
  'toSet',
  'expand',
  'forEach',
}.contains(name);
