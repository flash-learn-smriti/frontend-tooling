import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const String _message =
    'this Left drops an unexpected exception without reporting it; pass it to '
    'captureStorageFailure or captureException first';

/// `smriti/unreported-failure`: data code that turns an exception into a
/// `Left` without capturing it.
class UnreportedFailureRule extends AstLintRule {
  const UnreportedFailureRule()
    : super(
        id: 'smriti/unreported-failure',
        guide: 'docs/guides/error_handling.md#Lint rules',
        covers: const <String>[
          'smriti/unreported-failure',
          'drops the exception without reporting it',
        ],
      );

  @override
  bool appliesTo(String path) =>
      isAppLibSource(path) && path.contains('/data/');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('Left') || !source.contains('Failure')) {
      return const <LintViolation>[];
    }
    final _Dropped v = _Dropped();
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode node in v.found) at(path, unit, node, _message),
    ];
  }
}

class _Dropped extends RecursiveAstVisitor<void> {
  final List<AstNode> found = <AstNode>[];

  @override
  void visitFunctionExpression(FunctionExpression node) {
    final List<FormalParameter>? params = node.parameters?.parameters;
    if (params != null &&
        params.length == 1 &&
        _isWildcard(params.single.name?.lexeme) &&
        _droppedLeft(node.body) != null) {
      found.add(params.single);
    }
    super.visitFunctionExpression(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    final String? variable = node.exceptionParameter?.name.lexeme;
    if (node.exceptionParameter == null || _isWildcard(variable)) {
      final AstNode? left = _droppedLeft(node.body);
      if (left != null) {
        found.add(left);
      }
    }
    super.visitCatchClause(node);
  }
}

bool _isWildcard(String? name) => name == '_' || name == '__';

AstNode? _droppedLeft(AstNode body) {
  final _Body scan = _Body();
  body.accept(scan);
  return scan.reports ? null : scan.left;
}

class _Body extends RecursiveAstVisitor<void> {
  AstNode? left;
  bool reports = false;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'Left' &&
        _carriesFailure(node.argumentList)) {
      left ??= node;
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    if (name == 'Left' && _carriesFailure(node.argumentList)) {
      left ??= node;
    } else if (name.startsWith('capture')) {
      reports = true;
    }
    super.visitMethodInvocation(node);
  }
}

bool _carriesFailure(ArgumentList args) =>
    args.arguments.length == 1 &&
    _unexpected.hasMatch(args.arguments.single.toSource());

final RegExp _unexpected = RegExp(r'^Failure\.(?:storage|unknown)\(');
