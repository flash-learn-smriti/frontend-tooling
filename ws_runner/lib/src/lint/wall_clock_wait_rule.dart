import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

/// `smriti/wall-clock-wait`: no `Future.delayed` with a non-zero duration and
/// no `sleep(` in `test/`; time is driven by `fakeAsync` or `tester.pump(d)`.
class WallClockWaitRule extends TestLintRule {
  const WallClockWaitRule()
    : super(
        id: 'smriti/wall-clock-wait',
        covers: const <String>[
          'smriti/wall-clock-wait',
          'Future.delayed',
          'sleep(',
        ],
      );

  @override
  bool appliesTo(String path) =>
      super.appliesTo(path) && !isIntegrationTestSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('delayed') && !source.contains('sleep')) {
      return const <LintViolation>[];
    }
    final _Waits v = _Waits();
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.found)
        at(
          path,
          unit,
          n,
          'waits on the wall clock; drive time with fakeAsync '
          '(`async.elapse(d)`) or `tester.pump(d)`, or wait on a Completer',
        ),
    ];
  }
}

bool _isZero(Expression? e) => switch (e) {
  null => true,
  PrefixedIdentifier(
    :final SimpleIdentifier prefix,
    :final SimpleIdentifier identifier,
  ) =>
    prefix.name == 'Duration' && identifier.name == 'zero',
  InstanceCreationExpression(
    :final ConstructorName constructorName,
    :final ArgumentList argumentList,
  ) =>
    constructorName.type.name.lexeme == 'Duration' && _zeroArgs(argumentList),
  MethodInvocation(
    :final Expression? target,
    :final SimpleIdentifier methodName,
    :final ArgumentList argumentList,
  ) =>
    target == null && methodName.name == 'Duration' && _zeroArgs(argumentList),
  _ => false,
};

bool _zeroArgs(ArgumentList args) => args.arguments.every(
  (Argument a) => switch (a) {
    NamedArgument(:final Expression argumentExpression) =>
      argumentExpression is IntegerLiteral && argumentExpression.value == 0,
    _ => false,
  },
);

class _Waits extends RecursiveAstVisitor<void> {
  final List<AstNode> found = <AstNode>[];

  bool _isFuture(Expression? e) => switch (e) {
    SimpleIdentifier(:final String name) => name == 'Future',
    _ => false,
  };

  void _delayed(AstNode node, ArgumentList args) {
    final List<Expression> positional = args.arguments
        .whereType<Expression>()
        .toList();
    if (!_isZero(positional.isEmpty ? null : positional.first)) {
      found.add(node);
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    if (name == 'delayed' && _isFuture(node.target)) {
      _delayed(node, node.argumentList);
    } else if (name == 'sleep' && node.target == null) {
      found.add(node);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final ConstructorName c = node.constructorName;
    if (c.type.name.lexeme == 'Future' && c.name?.name == 'delayed') {
      _delayed(node, node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }
}
