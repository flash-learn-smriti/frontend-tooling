import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

final RegExp _data = RegExp('/lib/src/(.+/)?data/');

/// `smriti/stream-handle-error`: no `.handleError(` on a stream in the data
/// layer; use `StreamTransformer.fromHandlers`.
class StreamHandleErrorRule extends AstLintRule {
  @override
  String get id => 'smriti/stream-handle-error';

  @override
  String get guide => 'docs/guides/error_handling.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/stream-handle-error',
    '.handleError(',
  ];

  @override
  bool appliesTo(String path) => isAppLibSource(path) && _data.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('handleError')) {
      return const <LintViolation>[];
    }
    final _Handlers v = _Handlers();
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.found)
        at(
          path,
          unit,
          n,
          '`.handleError` on a stream DAO; use `StreamTransformer.fromHandlers`',
        ),
    ];
  }
}

class _Handlers extends RecursiveAstVisitor<void> {
  final List<AstNode> found = <AstNode>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'handleError' && node.target != null) {
      found.add(node.methodName);
    }
    super.visitMethodInvocation(node);
  }
}
