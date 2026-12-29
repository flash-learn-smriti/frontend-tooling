import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

final RegExp _debugOverride = RegExp(r'^debug\w*Override$');
const String _platformHelper = 'withTargetPlatform';

/// `smriti/end-of-test-teardown`: flutter_test checks semantics handles and
/// `debug…Override`s at the end of the test body, before `addTearDown` runs.
/// So no `addTearDown(handle.dispose)` on a `SemanticsHandle`, and no
/// assignment to a `debug…Override` outside a `withTargetPlatform` helper.
class EndOfTestTeardownRule extends TestLintRule {
  const EndOfTestTeardownRule()
    : super(
        id: 'smriti/end-of-test-teardown',
        covers: const <String>[
          'smriti/end-of-test-teardown',
          'SemanticsHandle',
          'withTargetPlatform',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('Override') && !source.contains('Semantics')) {
      return const <LintViolation>[];
    }
    final _Handles handles = _Handles();
    unit!.accept(handles);
    final _Teardowns v = _Teardowns(handles.names);
    unit.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.disposals)
        at(
          path,
          unit,
          n,
          'the SemanticsHandle is checked before addTearDown runs; '
          'use `withSemantics(tester, (handle) async {…})` from test_support',
        ),
      for (final (AstNode n, String name) in v.overrides)
        at(
          path,
          unit,
          n,
          'assigns $name in the test body, which leaks when the test fails; '
          'use `withTargetPlatform(platform, () async {…})` from test_support',
        ),
    ];
  }
}

class _Handles extends RecursiveAstVisitor<void> {
  final Set<String> names = <String>{};

  @override
  void visitVariableDeclarationList(VariableDeclarationList node) {
    final bool typed = node.type?.toSource() == 'SemanticsHandle';
    for (final VariableDeclaration v in node.variables) {
      if (typed ||
          (v.initializer?.toSource().contains('ensureSemantics(') ?? false)) {
        names.add(v.name.lexeme);
      }
    }
    super.visitVariableDeclarationList(node);
  }
}

class _Teardowns extends RecursiveAstVisitor<void> {
  _Teardowns(this.handles);

  final Set<String> handles;
  final List<AstNode> disposals = <AstNode>[];
  final List<(AstNode, String)> overrides = <(AstNode, String)>[];
  int _helperDepth = 0;

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final bool helper = node.name.lexeme == _platformHelper;
    if (helper) {
      _helperDepth++;
    }
    super.visitFunctionDeclaration(node);
    if (helper) {
      _helperDepth--;
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null &&
        node.methodName.name == 'addTearDown' &&
        node.argumentList.arguments.length == 1 &&
        _disposesHandle(node.argumentList.arguments.first)) {
      disposals.add(node);
    }
    super.visitMethodInvocation(node);
  }

  bool _disposesHandle(Argument a) {
    final String s = a.toSource().replaceAll(RegExp(r'\s'), '');
    for (final String h in handles) {
      if (s == '$h.dispose' ||
          s == '()=>$h.dispose()' ||
          s == '(){$h.dispose();}') {
        return true;
      }
    }
    return false;
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final Expression lhs = node.leftHandSide;
    final String? name = switch (lhs) {
      SimpleIdentifier(:final String name) => name,
      PrefixedIdentifier(:final SimpleIdentifier identifier) => identifier.name,
      _ => null,
    };
    if (_helperDepth == 0 && name != null && _debugOverride.hasMatch(name)) {
      overrides.add((node, name));
    }
    super.visitAssignmentExpression(node);
  }
}
