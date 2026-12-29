import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

const Set<String> _wildcards = <String>{'any', 'captureAny'};

/// `smriti/verify-once`: in one test body, a call already matched by
/// `verify` or `verifyInOrder` is not verified again. Two verifications
/// overlap when they share receiver and method and either has the same
/// arguments or matches every argument with `any`/`captureAny`.
/// `clearInteractions`/`reset` on the receiver starts it afresh.
class VerifyOnceRule extends TestLintRule {
  const VerifyOnceRule()
    : super(
        id: 'smriti/verify-once',
        covers: const <String>[
          'smriti/verify-once',
          'already verified',
          'verifyInOrder',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('verify')) {
      return const <LintViolation>[];
    }
    final _Bodies v = _Bodies();
    unit!.accept(v);
    final List<LintViolation> out = <LintViolation>[];
    for (final List<_Event> events in v.bodies.values) {
      _scanBody(path, unit, events, out);
    }
    return out;
  }

  void _scanBody(
    String path,
    CompilationUnit unit,
    List<_Event> events,
    List<LintViolation> out,
  ) {
    final List<_Verified> seen = <_Verified>[];
    for (final _Event e in events) {
      switch (e) {
        case _Reset(:final String receiver):
          seen.removeWhere((_Verified s) => s.receiver == receiver);
        case final _Verified s:
          if (seen.any(s.overlaps)) {
            out.add(_duplicate(path, unit, s));
          }
          seen.add(s);
      }
    }
  }

  LintViolation _duplicate(String path, CompilationUnit unit, _Verified s) =>
      at(
        path,
        unit,
        s.node,
        '`${s.receiver}.${s.method}` is already verified in this '
        'test; merge into one verify with `.called(n)`, or one '
        'verifyInOrder',
      );
}

sealed class _Event {}

class _Reset extends _Event {
  _Reset(this.receiver);

  final String receiver;
}

class _Verified extends _Event {
  _Verified(this.node, this.receiver, this.method, this.args);

  final AstNode node;
  final String receiver;
  final String method;
  final ArgumentList args;

  late final String _argsSource = args.toSource();
  late final bool _wild = args.arguments.every((Argument a) {
    final Expression x = a.argumentExpression;
    return x is MethodInvocation &&
        x.target == null &&
        _wildcards.contains(x.methodName.name);
  });

  late final int _positional = args.arguments
      .where((Argument a) => a is! NamedArgument)
      .length;
  late final Set<String> _names = <String>{
    for (final Argument a in args.arguments)
      if (a is NamedArgument) a.name.lexeme,
  };

  bool overlaps(_Verified o) =>
      _sameTarget(o) && (o._argsSource == _argsSource || _wild || o._wild);

  bool _sameTarget(_Verified o) =>
      o.receiver == receiver && o.method == method && _sameShape(o);

  bool _sameShape(_Verified o) =>
      o._positional == _positional &&
      o._names.length == _names.length &&
      o._names.containsAll(_names);
}

class _Bodies extends RecursiveAstVisitor<void> {
  final Map<AstNode, List<_Event>> bodies = <AstNode, List<_Event>>{};
  final Set<AstNode> _closures = <AstNode>{};

  AstNode? _body(AstNode n) => enclosingBody(n, skip: _closures.contains);

  void _add(AstNode at, _Event e) {
    final AstNode? body = _body(at);
    if (body != null) {
      (bodies[body] ??= <_Event>[]).add(e);
    }
  }

  void _verified(AstNode at, Expression closure) {
    if (closure is! FunctionExpression) {
      return;
    }
    _closures.add(closure);
    final FunctionBody b = closure.body;
    if (b is! ExpressionFunctionBody) {
      return;
    }
    final Expression call = b.expression;
    if (call is MethodInvocation && call.target != null) {
      _add(
        at,
        _Verified(
          at,
          call.target!.toSource(),
          call.methodName.name,
          call.argumentList,
        ),
      );
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    final List<Expression> args = node.target == null
        ? positionalArguments(node)
        : const <Expression>[];
    if (args.isNotEmpty) {
      _record(node, name, args);
    }
    super.visitMethodInvocation(node);
  }

  void _record(MethodInvocation node, String name, List<Expression> args) {
    if (name == 'verify') {
      _verified(node, args.first);
    } else if (name == 'verifyInOrder') {
      _verifiedInOrder(node, args.first);
    } else if (name == 'clearInteractions' || name == 'reset') {
      _resets(node, args);
    }
  }

  void _verifiedInOrder(MethodInvocation node, Expression first) {
    if (first is! ListLiteral) {
      return;
    }
    for (final CollectionElement el in first.elements) {
      if (el is Expression) {
        _verified(node, el);
      }
    }
  }

  void _resets(MethodInvocation node, List<Expression> args) {
    for (final Expression a in args) {
      _add(node, _Reset(a.toSource()));
    }
  }
}
