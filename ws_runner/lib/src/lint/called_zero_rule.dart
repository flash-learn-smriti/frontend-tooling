import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

/// `smriti/called-zero`: no `verify(…).called(0)`, computed or literal; a
/// call that must not happen is asserted with `verifyNever`.
class CalledZeroRule extends TestLintRule {
  const CalledZeroRule()
    : super(
        id: 'smriti/called-zero',
        covers: const <String>[
          'smriti/called-zero',
          'called(0)',
          'verifyNever',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('called(')) {
      return const <LintViolation>[];
    }
    final _CalledZero v = _CalledZero();
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.found)
        at(
          path,
          unit,
          n,
          'called(0) passes a call that never matched; use verifyNever, '
          'and split a conditional count into two tests',
        ),
    ];
  }
}

class _CalledZero extends RecursiveAstVisitor<void> {
  final List<AstNode> found = <AstNode>[];

  bool _zero(Expression e) => switch (e) {
    IntegerLiteral(:final int? value) => value == 0,
    ParenthesizedExpression(:final Expression expression) => _zero(expression),
    ConditionalExpression(
      :final Expression thenExpression,
      :final Expression elseExpression,
    ) =>
      _zero(thenExpression) || _zero(elseExpression),
    _ => false,
  };

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_isCalledZero(node)) {
      found.add(node.methodName);
    }
    super.visitMethodInvocation(node);
  }

  bool _isCalledZero(MethodInvocation node) {
    final NodeList<Argument> args = node.argumentList.arguments;
    final bool isCalled =
        node.methodName.name == 'called' && node.target != null;
    if (!isCalled || args.length != 1) {
      return false;
    }
    final Argument arg = args.first;
    return arg is Expression && _zero(arg);
  }
}
