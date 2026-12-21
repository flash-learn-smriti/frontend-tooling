import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/function-length`: a hand-written top-level function, method or
/// constructor under an app's or a package's `lib/` has a body of at most
/// [maxLines] lines; extract private helpers past that.
class FunctionLengthRule extends StructureRule {
  FunctionLengthRule({this.maxLines = 60});

  final int maxLines;

  @override
  String get id => 'smriti/function-length';

  @override
  String get guide => layoutLintGuide;
  @override
  List<String> get covers => const <String>['smriti/function-length'];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final _Bodies v = _Bodies();
    unit!.accept(v);
    return <LintViolation>[
      for (final (String name, AstNode node, FunctionBody body) in v.bodies)
        if (_lines(unit, body) case final int n when n > maxLines)
          at(
            path,
            unit,
            node,
            '$name has a $n-line body; extract helpers to stay within '
            '$maxLines',
          ),
    ];
  }
}

int _lines(CompilationUnit unit, FunctionBody body) =>
    unit.lineInfo.getLocation(body.end).lineNumber -
    unit.lineInfo.getLocation(body.offset).lineNumber +
    1;

class _Bodies extends RecursiveAstVisitor<void> {
  final List<(String, AstNode, FunctionBody)> bodies =
      <(String, AstNode, FunctionBody)>[];

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.parent is CompilationUnit) {
      bodies.add((node.name.lexeme, node, node.functionExpression.body));
    }
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    bodies.add((node.name.lexeme, node, node.body));
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final String? named = node.name?.lexeme;
    bodies.add((
      named == null ? 'the constructor' : 'constructor $named',
      node,
      node.body,
    ));
    super.visitConstructorDeclaration(node);
  }
}
