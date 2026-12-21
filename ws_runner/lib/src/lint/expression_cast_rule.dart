import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const String _generatedSuffix = '${'.g'}.dart';

/// `smriti/expression-cast`: no cast to `Expression<T>`; keep the declared
/// type and read with `row.read<T>`.
class ExpressionCastRule extends TestLintRule {
  @override
  String get id => 'smriti/expression-cast';

  @override
  List<String> get covers => const <String>[
    'smriti/expression-cast',
    'as Expression<',
  ];

  @override
  bool appliesTo(String path) =>
      !path.endsWith(_generatedSuffix) &&
      (isAppLibSource(path) ||
          isTestSource(path) ||
          isIntegrationTestSource(path));

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('Expression')) {
      return const <LintViolation>[];
    }
    final _Casts v = _Casts();
    unit!.accept(v);
    return <LintViolation>[
      for (final AsExpression c in v.found)
        at(
          path,
          unit,
          c,
          'a cast to `Expression<T>` throws at runtime when the declared '
          'type differs; keep the declared type and read with `row.read<T>`',
        ),
    ];
  }
}

class _Casts extends RecursiveAstVisitor<void> {
  final List<AsExpression> found = <AsExpression>[];

  @override
  void visitAsExpression(AsExpression node) {
    final TypeAnnotation type = node.type;
    if (type is NamedType &&
        type.name.lexeme == 'Expression' &&
        type.typeArguments != null) {
      found.add(node);
    }
    super.visitAsExpression(node);
  }
}
