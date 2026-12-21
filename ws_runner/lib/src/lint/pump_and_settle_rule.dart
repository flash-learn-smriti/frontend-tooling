import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

/// `smriti/pump-and-settle`: no `pumpAndSettle()` in `integration_test/`; in
/// a widget test each one needs a `lint-allow`.
class PumpAndSettleRule extends TestLintRule {
  @override
  String get id => 'smriti/pump-and-settle';

  @override
  List<String> get covers => const <String>[
    'smriti/pump-and-settle',
    'pumpAndSettle',
  ];

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('pumpAndSettle')) {
      return const <LintViolation>[];
    }
    final _Settles v = _Settles();
    unit!.accept(v);
    final String message = isIntegrationTestSource(path)
        ? 'pumpAndSettle in a device flow; use `pumpFor(tester, duration)` or '
              '`pumpUntilFound(tester, finder)` from test_support'
        : 'pumpAndSettle hangs on looping animations; use `pumpFor` or '
              '`pumpUntilFound` from test_support, or add `// lint-allow: '
              '$id — <why it settles>`';
    return <LintViolation>[
      for (final AstNode n in v.found) at(path, unit, n, message),
    ];
  }
}

class _Settles extends RecursiveAstVisitor<void> {
  final List<AstNode> found = <AstNode>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'pumpAndSettle') {
      found.add(node.methodName);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (node.propertyName.name == 'pumpAndSettle') {
      found.add(node.propertyName);
    }
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (node.identifier.name == 'pumpAndSettle') {
      found.add(node.identifier);
    }
    super.visitPrefixedIdentifier(node);
  }
}
