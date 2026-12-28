import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/quality/context.dart';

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

void checkHiddenDependencies(QualityContext context) {
  for (final String path in context.targets) {
    if (!context.sources.containsKey(path) ||
        _compositionRoot.hasMatch(path) ||
        _adapterPath.hasMatch(path)) {
      continue;
    }
    final CompilationUnit unit = context.unit(path);
    final Set<String> mutableGlobals = <String>{
      for (final CompilationUnitMember declaration in unit.declarations)
        if (declaration is TopLevelVariableDeclaration &&
            !declaration.variables.isConst &&
            !declaration.variables.isFinal)
          for (final VariableDeclaration variable
              in declaration.variables.variables)
            variable.name.lexeme,
    };
    _DependencyVisitor(
      context,
      path,
      mutableGlobals,
    ).visitCompilationUnit(unit);
  }
}

class _DependencyVisitor extends RecursiveAstVisitor<void> {
  _DependencyVisitor(this.context, this.path, this.mutableGlobals);

  final QualityContext context;
  final String path;
  final Set<String> mutableGlobals;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (mutableGlobals.contains(node.name) &&
        node.parent is! VariableDeclaration &&
        node.parent is! NamedType &&
        node.parent is! MethodInvocation) {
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
    final String targetName = target is SimpleIdentifier
        ? target.name
        : target is PrefixedIdentifier
        ? target.prefix.name
        : '';
    if (target == null &&
        _externalTypes.contains(name) &&
        !_inCompositionClass(node)) {
      context.report(_rule, path, node.offset, 'Direct construction of $name');
    }
    if (target is SimpleIdentifier &&
        _externalTypes.contains(target.name) &&
        !_inCompositionClass(node)) {
      context.report(
        _rule,
        path,
        node.offset,
        'Direct construction of ${target.name}',
      );
    }
    if (target == null &&
        name == 'Random' &&
        node.argumentList.arguments.isEmpty) {
      context.report(_rule, path, node.offset, 'Uncontrolled Random');
    }
    if (!_isUiCompositionPath(path) &&
        ((targetName == 'GetIt' &&
                (name == 'instance' || name == 'I' || name == 'get')) ||
            (target?.toSource().startsWith('GetIt.') == true &&
                name == 'get') ||
            (targetName == 'sl' && name == 'call'))) {
      context.report(
        _rule,
        path,
        node.offset,
        'Service locator lookup via $targetName',
      );
    }
    if (targetName == 'DateTime' && name == 'now') {
      context.report(_rule, path, node.offset, 'Ambient DateTime.now');
    }
    super.visitMethodInvocation(node);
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
}
