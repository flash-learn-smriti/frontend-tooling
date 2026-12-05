import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const Set<String> _guards = <String>{'isClosed', 'isDone'};

/// `smriti/emit-after-await`: in a bloc or a cubit (or an extension on one),
/// an `emit(` that follows an `await` in the same async body (synchronous
/// closures inside it, such as a `result.match` callback, count as part of
/// it) has an
/// `isClosed` check (`if (isClosed) { return; }`) between the two.
class EmitAfterAwaitRule extends StructureRule {
  @override
  String get id => 'smriti/emit-after-await';

  @override
  String get guide => stateLintGuide;
  @override
  List<String> get covers => const <String>[
    'smriti/emit-after-await',
    'emit after an await',
    'isClosed',
  ];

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
    if (!source.contains('await') || !source.contains('emit')) {
      return const <LintViolation>[];
    }
    final _Bodies v = _Bodies();
    for (final CompilationUnitMember d in unit!.declarations) {
      if ((d is ClassDeclaration && isBlocClass(d)) ||
          (d is ExtensionDeclaration && isBlocExtension(d))) {
        d.accept(v);
      }
    }
    return <LintViolation>[
      for (final MethodInvocation e in v.unguarded)
        at(
          path,
          unit,
          e,
          '`emit` after an `await` without an `isClosed` check; add '
          '`if (isClosed) { return; }` after the await',
        ),
    ];
  }
}

class _Bodies extends RecursiveAstVisitor<void> {
  final List<MethodInvocation> unguarded = <MethodInvocation>[];

  @override
  void visitBlockFunctionBody(BlockFunctionBody node) {
    _check(node);
    super.visitBlockFunctionBody(node);
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    _check(node);
    super.visitExpressionFunctionBody(node);
  }

  void _check(FunctionBody body) {
    if (!body.isAsynchronous) {
      return;
    }
    final _Events e = _Events(body);
    body.accept(e);
    for (final MethodInvocation emit in e.emits) {
      final int end = emit.argumentList.end;
      final int? lastAwait = e.awaits
          .where((int a) => a < end)
          .fold<int?>(null, (int? m, int a) => m == null || a > m ? a : m);
      if (lastAwait == null) {
        continue;
      }
      final bool guarded = e.guards.any(
        (int g) => g > lastAwait && g < emit.offset,
      );
      if (!guarded) {
        unguarded.add(emit);
      }
    }
  }
}

class _Events extends RecursiveAstVisitor<void> {
  _Events(this.body);

  final FunctionBody body;
  final List<int> awaits = <int>[];
  final List<int> guards = <int>[];
  final List<MethodInvocation> emits = <MethodInvocation>[];

  bool _own(AstNode n) {
    for (AstNode? a = n.parent; a != null; a = a.parent) {
      if (a is FunctionBody && (a.isAsynchronous || a == body)) {
        return a == body;
      }
    }
    return false;
  }

  @override
  void visitAwaitExpression(AwaitExpression node) {
    if (_own(node)) {
      awaits.add(node.offset);
    }
    super.visitAwaitExpression(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    if (node.awaitKeyword != null && _own(node)) {
      awaits.add(node.offset);
    }
    super.visitForStatement(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_guards.contains(node.name) && _own(node)) {
      guards.add(node.offset);
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null && node.methodName.name == 'emit' && _own(node)) {
      emits.add(node);
    }
    super.visitMethodInvocation(node);
  }
}
