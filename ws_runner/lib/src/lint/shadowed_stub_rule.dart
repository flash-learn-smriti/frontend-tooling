import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

const Set<String> _anyNames = <String>{'any', 'captureAny'};
const Set<String> _answers = <String>{'thenReturn', 'thenAnswer'};
const Set<String> _bodies = <String>{'test', 'testWidgets', 'blocTest'};
const String _setUp = 'setUp';
const String _message =
    'this stub returns what the any() stub in setUp already returns, so '
    'wrong arguments still pass; drop it and verify the call with the '
    'literal arguments';

final RegExp _spaces = RegExp(r'\s+');
final RegExp _aroundPunctuation = RegExp(r'\s*([^\w\s])\s*');

typedef _Stub = ({String key, String answer, bool anyArgs});

typedef _Index = ({
  Map<String, Set<String>> setUpAnswers,
  List<(MethodInvocation, _Stub)> literals,
});

/// `smriti/shadowed-stub`: a literal-argument stub in a case that returns what
/// a `setUp` `any()` stub of the same call already returns.
class ShadowedStubRule extends TestLintRule {
  const ShadowedStubRule()
    : super(
        id: 'smriti/shadowed-stub',
        covers: const <String>['smriti/shadowed-stub'],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!_mayStub(source)) {
      return const <LintViolation>[];
    }
    final CompilationUnit u = unit!;
    final _Index index = _indexStubs(u);
    if (index.setUpAnswers.isEmpty) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final (MethodInvocation stubCall, _Stub stub) in index.literals)
        if (index.setUpAnswers[stub.key]?.contains(stub.answer) ?? false)
          at(path, u, stubCall, _message),
    ];
  }
}

bool _mayStub(String source) =>
    source.contains(_setUp) &&
    (source.contains('any(') || source.contains('captureAny('));

_Index _indexStubs(CompilationUnit u) {
  final Map<String, Set<String>> setUpAnswers = <String, Set<String>>{};
  final List<(MethodInvocation, _Stub)> literals =
      <(MethodInvocation, _Stub)>[];
  for (final MethodInvocation stubCall in topLevelCalls(u, const <String>{
    'when',
  })) {
    final _Stub? stub = _stub(stubCall);
    if (stub != null) {
      _sortStub(stubCall, stub, setUpAnswers, literals);
    }
  }
  return (setUpAnswers: setUpAnswers, literals: literals);
}

void _sortStub(
  MethodInvocation stubCall,
  _Stub stub,
  Map<String, Set<String>> setUpAnswers,
  List<(MethodInvocation, _Stub)> literals,
) {
  final String? scope = _scope(stubCall);
  if (stub.anyArgs) {
    if (scope == _setUp) {
      setUpAnswers.putIfAbsent(stub.key, () => <String>{}).add(stub.answer);
    }
  } else if (scope != null && _bodies.contains(scope)) {
    literals.add((stubCall, stub));
  }
}

_Stub? _stub(MethodInvocation stubCall) {
  final AstNode? parent = stubCall.parent;
  if (parent is! MethodInvocation ||
      !identical(parent.target, stubCall) ||
      !_answers.contains(parent.methodName.name)) {
    return null;
  }
  final List<Expression> answer = positionalArguments(parent);
  final List<Expression> stubbed = positionalArguments(stubCall);
  if (answer.length != 1 || stubbed.length != 1) {
    return null;
  }
  final Expression closure = stubbed.first;
  if (closure is! FunctionExpression) {
    return null;
  }
  final FunctionBody body = closure.body;
  if (body is! ExpressionFunctionBody) {
    return null;
  }
  final Expression call = body.expression;
  if (call is! MethodInvocation || call.target == null) {
    return null;
  }
  return (
    key: '${call.target!.toSource()}.${call.methodName.name}',
    answer: _squash(answer.first.toSource()),
    anyArgs: call.argumentList.arguments.any(_isAny),
  );
}

bool _isAny(Argument argument) {
  final Expression? value = switch (argument) {
    NamedArgument(:final Expression argumentExpression) => argumentExpression,
    Expression() => argument,
    _ => null,
  };
  return value is MethodInvocation &&
      value.target == null &&
      _anyNames.contains(value.methodName.name);
}

String? _scope(AstNode node) {
  for (AstNode? p = node.parent; p != null; p = p.parent) {
    if (p is MethodInvocation && p.target == null) {
      final String name = p.methodName.name;
      if (name == _setUp || _bodies.contains(name)) {
        return name;
      }
    }
  }
  return null;
}

String _squash(String source) => source
    .replaceAll(_spaces, ' ')
    .replaceAllMapped(_aroundPunctuation, (Match m) => m[1]!);
