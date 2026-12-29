import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

/// The exception names the agentctl gate's failure classifier matches.
const Set<String> gatePatternExceptions = <String>{
  'TimeoutException',
  'TestFailure',
  'LateInitializationError',
  'ProviderNotFoundException',
};

/// `smriti/gate-pattern-exception`: a test never throws a type whose name the
/// gate classifier reads as a real failure.
class GatePatternExceptionRule extends TestLintRule {
  const GatePatternExceptionRule()
    : super(
        id: 'smriti/gate-pattern-exception',
        covers: const <String>[
          'smriti/gate-pattern-exception',
          'TimeoutException',
        ],
      );

  @override
  bool appliesTo(String path) =>
      isTestSource(path) || isIntegrationTestSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final _Throws v = _Throws();
    unit!.accept(v);
    return <LintViolation>[
      for (final (ThrowExpression e, String type) in v.found)
        at(
          path,
          unit,
          e,
          '`throw $type` in a test matches a gate failure pattern; '
          'throw a neutrally named test-only class',
        ),
    ];
  }
}

class _Throws extends RecursiveAstVisitor<void> {
  final List<(ThrowExpression, String)> found = <(ThrowExpression, String)>[];

  @override
  void visitThrowExpression(ThrowExpression node) {
    final String? name = _thrownType(node.expression);
    if (name != null && gatePatternExceptions.contains(name)) {
      found.add((node, name));
    }
    super.visitThrowExpression(node);
  }

  String? _thrownType(Expression e) {
    if (e is InstanceCreationExpression) {
      return e.constructorName.type.name.lexeme;
    }
    if (e is MethodInvocation && e.target == null) {
      return e.methodName.name;
    }
    if (e is SimpleIdentifier) {
      return e.name;
    }
    return null;
  }
}
