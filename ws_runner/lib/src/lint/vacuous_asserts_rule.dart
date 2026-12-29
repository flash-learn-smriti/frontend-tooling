import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

const Set<String> _bools = <String>{'isTrue', 'isFalse', 'true', 'false'};
const Set<String> _eitherFlags = <String>{'isLeft', 'isRight'};
const String _atMostOneMessage =
    'an upper bound of at most one passes when nothing happened; pin the '
    'count with equals, hasLength or isEmpty';

/// `smriti/vacuous-asserts`: an `expect` that would pass whatever the code
/// under test did. Flags the same expression on both sides, a literal as the
/// actual value, a bare `isA<T>()` as the whole matcher, the same call on both
/// sides, the wall clock in an assertion, `isLeft()`/`isRight()` as the only
/// check on a result, `verify` of `captureException(any(), …)`, and an upper
/// bound of at most one on a count.
class VacuousAssertsRule extends TestLintRule {
  const VacuousAssertsRule()
    : super(
        id: 'smriti/vacuous-asserts',
        covers: const <String>[
          'smriti/vacuous-asserts',
          'captureException(any()',
          'lessThanOrEqualTo(1)',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!_mayHaveAsserts(source)) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[
      ..._expectViolations(path, source, unit!),
    ];
    if (source.contains('captureException')) {
      out.addAll(_anyExceptionViolations(path, unit));
    }
    if (source.contains('lessThan')) {
      out.addAll(_atMostOneViolations(path, unit));
    }
    return out;
  }

  List<LintViolation> _expectViolations(
    String path,
    String source,
    CompilationUnit unit,
  ) {
    final List<(String, AstNode)> clockLocals = source.contains('DateTime.')
        ? _clockLocals(unit)
        : const <(String, AstNode)>[];
    final List<LintViolation> out = <LintViolation>[];
    for (final (MethodInvocation call, Expression actual, Expression matcher)
        in expectCalls(unit)) {
      final String? why = _why(call, actual, matcher, clockLocals);
      if (why != null) {
        out.add(at(path, unit, call, why));
      }
    }
    return out;
  }

  List<LintViolation> _anyExceptionViolations(
    String path,
    CompilationUnit unit,
  ) {
    final List<LintViolation> out = <LintViolation>[];
    for (final MethodInvocation v in topLevelCalls(unit, const <String>{
      'verify',
    })) {
      if (_capturesAnyException(v)) {
        out.add(
          at(
            path,
            unit,
            v,
            'verify(captureException(any(), …)) passes for any error; match '
            'the thrown instance: `captureException(same(error), '
            'stackTrace: …)`',
          ),
        );
      }
    }
    return out;
  }

  List<LintViolation> _atMostOneViolations(String path, CompilationUnit unit) {
    final List<LintViolation> out = <LintViolation>[];
    for (final MethodInvocation v in topLevelCalls(unit, const <String>{
      'verify',
    })) {
      if (_verifiedAtMostOne(v)) {
        out.add(at(path, unit, v, _atMostOneMessage));
      }
    }
    return out;
  }

  String? _why(
    MethodInvocation call,
    Expression actual,
    Expression matcher,
    List<(String, AstNode)> clockLocals,
  ) {
    final String a = actual.toSource();
    final String m = matcher.toSource();
    return _trivialWhy(actual, matcher, a, m) ??
        _calleeWhy(actual, matcher) ??
        _clockWhy(call, clockLocals) ??
        _eitherWhy(call, actual, m) ??
        _countWhy(actual, matcher);
  }
}

bool _mayHaveAsserts(String source) =>
    source.contains('expect') ||
    source.contains('captureException') ||
    source.contains('lessThan');

String? _trivialWhy(Expression actual, Expression matcher, String a, String m) {
  if (a == m || m == 'equals($a)') {
    return 'compares `$a` with itself';
  }
  if (_isScalarLiteral(actual)) {
    return 'asserts the literal `$a`, not the code under test';
  }
  if (_bareIsA(matcher) && actual is! FunctionExpression) {
    return 'a bare `$m` checks only the type; add `.having(…)` for the '
        'fields that matter, or compare with the expected value';
  }
  return null;
}

String? _calleeWhy(Expression actual, Expression matcher) {
  final String? callee = _lowerCallee(actual);
  if (callee == null || callee != _lowerCallee(matcher)) {
    return null;
  }
  return 'both sides call `$callee`, so the expected value comes from the '
      'code under test; write the expected value out';
}

String? _clockWhy(MethodInvocation call, List<(String, AstNode)> clockLocals) {
  if (_readsClock(call.argumentList)) {
    return 'reads the wall clock; inject `Clock.fixed(…)` and assert the '
        'exact instant';
  }
  final Set<String> inScope = <String>{
    for (final (String name, AstNode scope) in clockLocals)
      if (scope.offset <= call.offset && call.end <= scope.end) name,
  };
  if (inScope.isNotEmpty && _mentions(call.argumentList, inScope)) {
    return 'brackets a value with a DateTime.now() local; inject '
        '`Clock.fixed(…)` and assert the exact instant';
  }
  return null;
}

String? _eitherWhy(MethodInvocation call, Expression actual, String m) {
  if (actual is! MethodInvocation ||
      !_bools.contains(m) ||
      !_isBareEitherFlag(actual)) {
    return null;
  }
  final String subject = actual.target!.toSource();
  if (_checkedElsewhere(call, subject)) {
    return null;
  }
  return '`${actual.methodName.name}()` is the only check on '
      '`$subject`; unwrap it and assert the failure type or the value';
}

bool _isBareEitherFlag(MethodInvocation e) =>
    e.target != null &&
    _eitherFlags.contains(e.methodName.name) &&
    e.argumentList.arguments.isEmpty;

String? _countWhy(Expression actual, Expression matcher) =>
    _isCount(actual) && _atMostOneBound(matcher) ? _atMostOneMessage : null;

bool _verifiedAtMostOne(MethodInvocation verify) {
  final AstNode? parent = verify.parent;
  if (parent is! MethodInvocation ||
      !identical(parent.target, verify) ||
      parent.methodName.name != 'called') {
    return false;
  }
  final List<Expression> args = positionalArguments(parent);
  return args.length == 1 && _atMostOneBound(args.first);
}

bool _atMostOneBound(Expression matcher) {
  if (matcher is! MethodInvocation || matcher.target != null) {
    return false;
  }
  final List<Expression> args = positionalArguments(matcher);
  if (args.length != 1) {
    return false;
  }
  final Expression arg = args.first;
  if (arg is! IntegerLiteral || arg.value == null) {
    return false;
  }
  final int value = arg.value!;
  return switch (matcher.methodName.name) {
    'lessThanOrEqualTo' => value >= 0 && value <= 1,
    'lessThan' => value >= 1 && value <= 2,
    _ => false,
  };
}

bool _isCount(Expression e) {
  final (String name, bool member) = switch (e) {
    SimpleIdentifier(:final String name) => (name, false),
    PrefixedIdentifier(:final SimpleIdentifier identifier) => (
      identifier.name,
      true,
    ),
    PropertyAccess(:final SimpleIdentifier propertyName) => (
      propertyName.name,
      true,
    ),
    _ => ('', false),
  };
  if (name.isEmpty) {
    return false;
  }
  if (member && name == 'length') {
    return true;
  }
  return name.endsWith('count') || name.endsWith('Count');
}

bool _bareIsA(Expression e) =>
    e is MethodInvocation &&
    e.target == null &&
    e.methodName.name == 'isA' &&
    e.argumentList.arguments.isEmpty;

String? _lowerCallee(Expression e) {
  final String? name = calleeName(e);
  if (name == null || e is! MethodInvocation) {
    return null;
  }
  final String last = name.split('.').last;
  if (last.isEmpty || last[0] != last[0].toLowerCase()) {
    return null;
  }
  return e.target == null ? name : '.${e.methodName.name}';
}

bool _capturesAnyException(MethodInvocation verify) {
  final List<Expression> args = positionalArguments(verify);
  if (args.isEmpty) {
    return false;
  }
  final Expression closure = args.first;
  if (closure is! FunctionExpression) {
    return false;
  }
  final Expression? call = _soleExpression(closure.body);
  if (call is! MethodInvocation || call.methodName.name != 'captureException') {
    return false;
  }
  final List<Expression> callArgs = positionalArguments(call);
  return callArgs.isNotEmpty && _isAnyCall(callArgs.first);
}

Expression? _soleExpression(FunctionBody body) => switch (body) {
  ExpressionFunctionBody(:final Expression expression) => expression,
  BlockFunctionBody(:final Block block)
      when block.statements.length == 1 &&
          block.statements.first is ExpressionStatement =>
    (block.statements.first as ExpressionStatement).expression,
  _ => null,
};

bool _isAnyCall(Expression e) =>
    e is MethodInvocation && e.methodName.name == 'any';

bool _isScalarLiteral(Expression e) =>
    e is BooleanLiteral ||
    e is NullLiteral ||
    e is IntegerLiteral ||
    e is DoubleLiteral ||
    e is SimpleStringLiteral;

List<(String, AstNode)> _clockLocals(CompilationUnit unit) {
  final _ClockLocals v = _ClockLocals();
  unit.accept(v);
  return v.found;
}

class _ClockLocals extends RecursiveAstVisitor<void> {
  final List<(String, AstNode)> found = <(String, AstNode)>[];

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final Expression? init = node.initializer;
    if (init != null && _readsClock(init)) {
      AstNode scope = node;
      while (scope.parent != null &&
          scope is! Block &&
          scope is! CompilationUnit) {
        scope = scope.parent!;
      }
      found.add((node.name.lexeme, scope));
    }
    super.visitVariableDeclaration(node);
  }
}

bool _mentions(AstNode node, Set<String> names) {
  final _Mentions v = _Mentions(names);
  node.accept(v);
  return v.found;
}

class _Mentions extends RecursiveAstVisitor<void> {
  _Mentions(this.names);

  final Set<String> names;
  bool found = false;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (names.contains(node.name)) {
      found = true;
    }
  }
}

bool _checkedElsewhere(MethodInvocation call, String subject) {
  final AstNode? body = enclosingBody(call);
  if (body == null) {
    return false;
  }
  final _Uses v = _Uses(call, subject);
  body.accept(v);
  return v.found;
}

class _Uses extends RecursiveAstVisitor<void> {
  _Uses(this.except, this.subject);

  final MethodInvocation except;
  final String subject;
  bool found = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (identical(node, except)) {
      return;
    }
    final String name = node.methodName.name;
    if (node.target == null &&
        name.startsWith('expect') &&
        node.argumentList.toSource().contains(subject)) {
      found = true;
      return;
    }
    if (node.target?.toSource() == subject && !_eitherFlags.contains(name)) {
      found = true;
      return;
    }
    super.visitMethodInvocation(node);
  }
}

bool _readsClock(AstNode node) {
  final _ClockRead v = _ClockRead();
  node.accept(v);
  return v.found;
}

class _ClockRead extends RecursiveAstVisitor<void> {
  bool found = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final Expression? target = node.target;
    if (target is SimpleIdentifier &&
        target.name == 'DateTime' &&
        (node.methodName.name == 'now' ||
            node.methodName.name == 'timestamp')) {
      found = true;
    }
    super.visitMethodInvocation(node);
  }
}
