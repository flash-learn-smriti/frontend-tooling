import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/quality/context.dart';

void checkParameterCount(QualityContext context) {
  for (final String path in context.targets) {
    context.unit(path).accept(_ParameterCountVisitor(context, path));
  }
}

class _ParameterCountVisitor extends RecursiveAstVisitor<void> {
  _ParameterCountVisitor(this.context, this.path);

  final QualityContext context;
  final String path;

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _check(
      context,
      path,
      node.functionExpression.parameters,
      node.offset,
      node.name.lexeme,
    );
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!_isExempt(node)) {
      final ClassDeclaration? owner = node
          .thisOrAncestorOfType<ClassDeclaration>();
      final String name = owner == null
          ? node.name.lexeme
          : '${owner.namePart.typeName.lexeme}.${node.name.lexeme}';
      _check(context, path, node.parameters, node.offset, name);
    }
    super.visitMethodDeclaration(node);
  }
}

bool _isExempt(MethodDeclaration method) =>
    (method.name.lexeme == 'build' &&
        method.returnType?.toSource() == 'Widget') ||
    method.metadata.any(
      (Annotation annotation) => annotation.name.name == 'override',
    );

void _check(
  QualityContext context,
  String path,
  FormalParameterList? parameters,
  int offset,
  String name,
) {
  final int count = parameters?.parameters.length ?? 0;
  if (count > 5) {
    context.report(
      'parameter-count',
      path,
      offset,
      '$name has $count formal parameters (limit: 5)',
    );
  }
}
