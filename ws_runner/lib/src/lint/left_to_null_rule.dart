import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

final RegExp _data = RegExp('/lib/src/(.+/)?data/');

/// `smriti/left-to-null`: `fold` or `getOrElse` whose left branch returns
/// `null`, which swallows the `Failure`.
class LeftToNullRule extends AstLintRule {
  @override
  String get id => 'smriti/left-to-null';

  @override
  String get guide => 'docs/guides/error_handling.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/left-to-null',
    'Left into null',
  ];

  @override
  bool appliesTo(String path) => isAppLibSource(path) && _data.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('fold') && !source.contains('getOrElse')) {
      return const <LintViolation>[];
    }
    final _Folds v = _Folds();
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.found)
        at(
          path,
          unit,
          n,
          'maps a Left to null; return the `Either` (or a typed fallback) '
          'instead',
        ),
    ];
  }
}

class _Folds extends RecursiveAstVisitor<void> {
  final List<AstNode> found = <AstNode>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    final NodeList<Argument> args = node.argumentList.arguments;
    final bool isFold = name == 'fold' || name == 'getOrElse';
    final Argument? first = args.isEmpty ? null : args.first;
    if (isFold && first is Expression && _returnsNull(first)) {
      found.add(node);
    }
    super.visitMethodInvocation(node);
  }
}

bool _returnsNull(Expression e) {
  if (e is! FunctionExpression) {
    return false;
  }
  final FunctionBody body = e.body;
  if (body is ExpressionFunctionBody) {
    return body.expression is NullLiteral;
  }
  if (body is BlockFunctionBody) {
    final List<Statement> s = body.block.statements;
    return s.length == 1 &&
        s.first is ReturnStatement &&
        (s.first as ReturnStatement).expression is NullLiteral;
  }
  return false;
}
