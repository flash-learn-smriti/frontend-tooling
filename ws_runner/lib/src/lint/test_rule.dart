import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

RegExp get _testPath =>
    HostLayout.anyMember(r'(?:test|integration_test)/.+\.dart$');
RegExp get _integrationPath => HostLayout.anyMember('integration_test/');

/// The guide section every test-hygiene rule enforces.
const String testLintGuide = 'docs/guides/testing.md#Lint rules';

/// Whether the root-relative [path] is Dart under a member's `test/` or
/// `integration_test/`.
bool isTestSource(String path) => _testPath.hasMatch(path);

/// Whether the root-relative [path] is under a member's `integration_test/`.
bool isIntegrationTestSource(String path) => _integrationPath.hasMatch(path);

/// A rule over the parsed test files of the workspace.
abstract class TestLintRule extends LintRule {
  const TestLintRule({
    required super.id,
    super.guide = testLintGuide,
    super.covers = const <String>[],
    super.needsUnit = true,
    super.crossFile = false,
  });

  @override
  bool appliesTo(String path) => isTestSource(path);

  /// The 1-based line of [node] in [unit].
  int lineOf(CompilationUnit unit, AstNode node) =>
      unit.lineInfo.getLocation(node.offset).lineNumber;

  /// [message] at [node]'s line.
  LintViolation at(
    String path,
    CompilationUnit unit,
    AstNode node,
    String message,
  ) => violation(path, lineOf(unit, node), message);
}

/// Every invocation of a top-level function named one of [names] in [unit]:
/// `name(…)` with no target. Unresolved parsing reads a constructor call
/// without `new` as one too.
List<MethodInvocation> topLevelCalls(CompilationUnit unit, Set<String> names) {
  final List<MethodInvocation> all = _targetless[unit] ??= _collectTargetless(
    unit,
  );
  return <MethodInvocation>[
    for (final MethodInvocation m in all)
      if (names.contains(m.methodName.name)) m,
  ];
}

final Expando<List<MethodInvocation>> _targetless =
    Expando<List<MethodInvocation>>();

List<MethodInvocation> _collectTargetless(CompilationUnit unit) {
  final _Calls v = _Calls();
  unit.accept(v);
  return v.found;
}

class _Calls extends RecursiveAstVisitor<void> {
  final List<MethodInvocation> found = <MethodInvocation>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null) {
      found.add(node);
    }
    super.visitMethodInvocation(node);
  }
}

/// The `expect(actual, matcher)` and `expectLater(actual, matcher)` calls in
/// [unit] that have both positional arguments.
List<(MethodInvocation, Expression, Expression)> expectCalls(
  CompilationUnit unit,
) => <(MethodInvocation, Expression, Expression)>[
  for (final MethodInvocation m in topLevelCalls(unit, const <String>{
    'expect',
    'expectLater',
  }))
    ..._pair(m),
];

List<(MethodInvocation, Expression, Expression)> _pair(MethodInvocation m) {
  final List<Expression> p = _positional(m);
  return p.length >= 2
      ? <(MethodInvocation, Expression, Expression)>[(m, p[0], p[1])]
      : const <(MethodInvocation, Expression, Expression)>[];
}

List<Expression> _positional(MethodInvocation m) =>
    m.argumentList.arguments.whereType<Expression>().toList();

/// The expression passed as the named argument [name] in [args], or `null`.
Expression? namedArgument(ArgumentList args, String name) {
  for (final NamedArgument a in args.arguments.whereType<NamedArgument>()) {
    if (a.name.lexeme == name) {
      return a.argumentExpression;
    }
  }
  return null;
}

/// The positional arguments of [m].
List<Expression> positionalArguments(MethodInvocation m) => _positional(m);

/// The name a call or constructor expression [e] invokes, or `null`: `f` for
/// `f(…)` and `a.f(…)`, `Foo` for `Foo(…)`, `const Foo(…)` and `Foo<T>(…)`,
/// `Foo.of` for `Foo.of(…)`.
String? calleeName(Expression e) => switch (e) {
  MethodInvocation(
    :final Expression? target,
    :final SimpleIdentifier methodName,
  )
      when target is SimpleIdentifier &&
          target.name.isNotEmpty &&
          target.name[0].toUpperCase() == target.name[0] &&
          target.name[0] != '_' =>
    '${target.name}.${methodName.name}',
  MethodInvocation(:final SimpleIdentifier methodName) => methodName.name,
  InstanceCreationExpression(:final ConstructorName constructorName) =>
    constructorName.name == null
        ? constructorName.type.name.lexeme
        : '${constructorName.type.name.lexeme}.${constructorName.name!.name}',
  _ => null,
};

/// The arguments of a call or constructor expression [e], or `null`.
ArgumentList? callArguments(Expression e) => switch (e) {
  MethodInvocation(:final ArgumentList argumentList) => argumentList,
  InstanceCreationExpression(:final ArgumentList argumentList) => argumentList,
  _ => null,
};

/// The closest enclosing function expression or declaration body of [node],
/// skipping the closures in [skip].
AstNode? enclosingBody(AstNode node, {bool Function(AstNode)? skip}) {
  for (AstNode? n = node.parent; n != null; n = n.parent) {
    if ((n is FunctionExpression || n is MethodDeclaration) &&
        !(skip?.call(n) ?? false)) {
      return n;
    }
  }
  return null;
}
