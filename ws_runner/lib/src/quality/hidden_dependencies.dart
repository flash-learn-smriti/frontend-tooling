import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/clock_rule.dart';
import 'package:ws_runner/src/quality/context.dart';

// quality-ignore: dependency-fan-out — the visitor's dependencies are the AST node types and identifiers it inspects

const String _rule = 'hidden-dependencies';
final RegExp _adapterPath = RegExp(
  r'(^|/)([^/]+_)?(adapter|data_source)\.dart$',
);
final RegExp _compositionRoot = RegExp(
  r'(^|/)(di|composition|compositions|bootstrap|main|io|adapters?)(/|\.|$)',
  caseSensitive: false,
);
final Set<String> _externalTypes = <String>{
  'HttpClient',
  'Client',
  'Dio',
  'Database',
  'DatabaseConnection',
  'SharedPreferences',
  'SecureStorage',
  'File',
  'Directory',
  'Socket',
  'WebSocket',
  'DriftDatabase',
  'Hive',
};

const Set<String> _locators = <String>{'sl', 'getIt'};
const Set<String> _lookups = <String>{'get', 'getAsync'};

void checkHiddenDependencies(QualityContext context) {
  final Map<String, Set<String>> globals = <String, Set<String>>{};
  for (final List<String> library in context.libraries.values) {
    final Set<String> shared = <String>{
      for (final String path in library) ..._mutableGlobals(context.unit(path)),
    };
    for (final String path in library) {
      globals[path] = shared;
    }
  }
  for (final String path in context.targets) {
    if (!context.sources.containsKey(path) ||
        _compositionRoot.hasMatch(path) ||
        _adapterPath.hasMatch(path)) {
      continue;
    }
    final CompilationUnit unit = context.unit(path);
    _DependencyVisitor(
      context,
      path,
      globals[path] ?? const <String>{},
    ).visitCompilationUnit(unit);
  }
}

Set<String> _mutableGlobals(CompilationUnit unit) => <String>{
  for (final CompilationUnitMember declaration in unit.declarations)
    if (declaration is TopLevelVariableDeclaration &&
        !declaration.variables.isConst &&
        !declaration.variables.isFinal)
      for (final VariableDeclaration variable
          in declaration.variables.variables)
        variable.name.lexeme,
};

bool _isMemberName(SimpleIdentifier node) => switch (node.parent) {
  final MethodInvocation parent =>
    parent.methodName == node && parent.realTarget != null,
  final PropertyAccess parent => parent.propertyName == node,
  final PrefixedIdentifier parent => parent.identifier == node,
  _ => false,
};

bool _isShadowed(SimpleIdentifier node) {
  for (AstNode? scope = node.parent; scope != null; scope = scope.parent) {
    final bool declares = switch (scope) {
      FunctionExpression() => _hasParameter(scope.parameters, node.name),
      MethodDeclaration() => _hasParameter(scope.parameters, node.name),
      ConstructorDeclaration() => _hasParameter(scope.parameters, node.name),
      Block() => scope.statements.whereType<VariableDeclarationStatement>().any(
        (VariableDeclarationStatement statement) =>
            statement.variables.variables.any(
              (VariableDeclaration variable) =>
                  variable.name.lexeme == node.name,
            ),
      ),
      _ => false,
    };
    if (declares) {
      return true;
    }
  }
  return false;
}

bool _hasParameter(FormalParameterList? parameters, String name) =>
    parameters?.parameters.any(
      (FormalParameter parameter) => parameter.name?.lexeme == name,
    ) ??
    false;

class _DependencyVisitor extends RecursiveAstVisitor<void> {
  _DependencyVisitor(this.context, this.path, this.mutableGlobals);

  final QualityContext context;
  final String path;
  final Set<String> mutableGlobals;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (mutableGlobals.contains(node.name) &&
        !_isMemberName(node) &&
        !_isShadowed(node)) {
      context.report(
        _rule,
        path,
        node.offset,
        'Mutable global read ${node.name}',
      );
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final String name = node.constructorName.type.name.lexeme;
    if (_externalTypes.contains(name) && !_inCompositionClass(node)) {
      context.report(_rule, path, node.offset, 'Direct construction of $name');
    }
    if (name == 'Random' && node.argumentList.arguments.isEmpty) {
      context.report(_rule, path, node.offset, 'Uncontrolled Random');
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    final Expression? target = node.target;
    final String targetName = _targetName(target);
    _checkConstruction(node, target, name);
    _checkRandom(node, target, name);
    _checkServiceLocator(node, target, targetName, name);
    _checkDateTime(node, targetName, name);
    super.visitMethodInvocation(node);
  }

  void _checkConstruction(
    MethodInvocation node,
    Expression? target,
    String name,
  ) {
    final String type = switch (target) {
      null => name,
      SimpleIdentifier() => _externalTypes.contains(name) ? name : target.name,
      PrefixedIdentifier() => target.identifier.name,
      _ => '',
    };
    if (_externalTypes.contains(type) && !_inCompositionClass(node)) {
      context.report(_rule, path, node.offset, 'Direct construction of $type');
    }
  }

  void _checkRandom(MethodInvocation node, Expression? target, String name) {
    if (target == null &&
        name == 'Random' &&
        node.argumentList.arguments.isEmpty) {
      context.report(_rule, path, node.offset, 'Uncontrolled Random');
    }
  }

  void _checkServiceLocator(
    MethodInvocation node,
    Expression? target,
    String targetName,
    String name,
  ) {
    if (!_isUiCompositionPath(path) &&
        _isServiceLocatorLookup(target, targetName, name)) {
      context.report(
        _rule,
        path,
        node.offset,
        'Service locator lookup via ${target == null ? name : targetName}',
      );
    }
  }

  void _checkDateTime(MethodInvocation node, String targetName, String name) {
    if (targetName == 'DateTime' &&
        (name == 'now' || name == 'timestamp') &&
        !const ClockRule().appliesTo(path)) {
      context.report(_rule, path, node.offset, 'Ambient DateTime.$name');
    }
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final Expression left = node.leftHandSide;
    if (left is PrefixedIdentifier && left.prefix.name.endsWith('State')) {
      context.report(
        _rule,
        path,
        node.offset,
        'Ambient mutable state ${left.name}',
      );
    }
    if (left is PropertyAccess) {
      final Expression? target = left.target;
      if (target is SimpleIdentifier && target.name.endsWith('State')) {
        context.report(
          _rule,
          path,
          node.offset,
          'Ambient mutable state ${left.propertyName.name}',
        );
      }
    }
    super.visitAssignmentExpression(node);
  }
}

String _targetName(Expression? target) => switch (target) {
  SimpleIdentifier() => target.name,
  PrefixedIdentifier() => target.prefix.name,
  _ => '',
};

bool _isServiceLocatorLookup(
  Expression? target,
  String targetName,
  String name,
) =>
    _isGetItLookup(targetName, name) ||
    (target?.toSource().startsWith('GetIt.') == true &&
        _lookups.contains(name)) ||
    _isLocatorLookup(targetName, name) ||
    (target == null && _locators.contains(name));

bool _isGetItLookup(String targetName, String name) =>
    targetName == 'GetIt' &&
    (name == 'instance' || name == 'I' || _lookups.contains(name));

bool _isLocatorLookup(String targetName, String name) =>
    _locators.contains(targetName) &&
    (name == 'call' || _lookups.contains(name));

bool _isUiCompositionPath(String path) =>
    RegExp(r'(^|/)presentation/(pages|widgets)(/|$)').hasMatch(path) ||
    RegExp(r'(^|/)[^/]*_bloc_widget\.dart$').hasMatch(path);

bool _inCompositionClass(AstNode node) {
  AstNode? parent = node.parent;
  while (parent != null && parent is! ClassDeclaration) {
    parent = parent.parent;
  }
  if (parent is! ClassDeclaration) {
    return false;
  }
  final String name = parent.namePart.typeName.lexeme;
  return name.endsWith('Composition') ||
      name.endsWith('Bootstrap') ||
      name.endsWith('Module');
}
