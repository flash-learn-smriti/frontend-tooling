import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// The guide section every hard-coded-value rule enforces.
const String uiLintGuide = 'docs/guides/design_system.md#Lint rules';

/// Whether the root-relative [path] is UI code: a member's
/// `lib/**/presentation/**` or `design`'s widgets. `design`'s theme and
/// `core`'s `UiConfig` are where the values live, so they are out.
bool isUiSource(String path) =>
    HostLayout.presentation.hasMatch(path) ||
    (HostLayout.designWidgetsPattern?.hasMatch(path) ?? false);

/// Whether the root-relative [path] is Dart under an app's or a package's
/// `lib/`.
bool isAppLibSource(String path) => HostLayout.appLib.hasMatch(path);

/// A rule over parsed Dart that reports at a node's line.
abstract class AstLintRule extends LintRule {
  const AstLintRule({
    required super.id,
    required super.guide,
    super.covers = const <String>[],
    super.needsUnit = true,
    super.crossFile = false,
  });

  /// [message] at [node]'s line.
  LintViolation at(
    String path,
    CompilationUnit unit,
    AstNode node,
    String message,
  ) => violation(
    path,
    unit.lineInfo.getLocation(node.offset).lineNumber,
    message,
  );
}

/// A rule over [isUiSource] files.
abstract class UiLintRule extends AstLintRule {
  const UiLintRule({
    required super.id,
    super.guide = uiLintGuide,
    super.covers = const <String>[],
    super.needsUnit = true,
    super.crossFile = false,
  });

  @override
  bool appliesTo(String path) => isUiSource(path);
}

/// The name a call or constructor node invokes, import prefix dropped:
/// `f` for `f(…)`, `Foo` for `Foo(…)` and `const Foo(…)`, `Foo.of` for
/// `Foo.of(…)`, `const Foo.of(…)` and `m.Foo.of(…)`, `x.f` is `null`.
String? uiCallee(AstNode n) => switch (n) {
  MethodInvocation(
    :final Expression? target,
    :final SimpleIdentifier methodName,
  ) =>
    _methodCallee(target, methodName),
  InstanceCreationExpression(:final ConstructorName constructorName) =>
    _constructorCallee(constructorName),
  _ => null,
};

String? _methodCallee(Expression? target, SimpleIdentifier methodName) {
  if (target == null) {
    return methodName.name;
  }
  final String? owner = _ownerName(target);
  return owner != null && _isTypeName(owner)
      ? '$owner.${methodName.name}'
      : null;
}

String? _ownerName(Expression target) => switch (target) {
  SimpleIdentifier(:final String name) => name,
  PrefixedIdentifier(:final SimpleIdentifier identifier) => identifier.name,
  _ => null,
};

String _constructorCallee(ConstructorName constructorName) {
  final NamedType type = constructorName.type;
  final String name = type.name.lexeme;
  final String? ctor = constructorName.name?.name;
  if (ctor != null) {
    return '$name.$ctor';
  }
  final String? prefix = type.importPrefix?.name.lexeme;
  return prefix != null && _isTypeName(prefix) ? '$prefix.$name' : name;
}

bool _isTypeName(String s) =>
    s.isNotEmpty && s[0] != '_' && s[0].toUpperCase() == s[0];

/// The arguments of a call or constructor node, or `null`.
ArgumentList? uiArguments(AstNode n) => switch (n) {
  MethodInvocation(:final ArgumentList argumentList) => argumentList,
  InstanceCreationExpression(:final ArgumentList argumentList) => argumentList,
  _ => null,
};

/// [e] without parentheses and a leading unary minus.
Expression bareExpression(Expression e) {
  Expression x = e;
  while (true) {
    if (x is ParenthesizedExpression) {
      x = x.expression;
    } else if (x is PrefixExpression && x.operator.lexeme == '-') {
      x = x.operand;
    } else {
      return x;
    }
  }
}

/// Whether [e] is a numeric literal other than zero.
bool isNonZeroNumber(Expression e) => switch (bareExpression(e)) {
  IntegerLiteral(:final int? value) => value != 0,
  DoubleLiteral(:final double value) => value != 0,
  _ => false,
};

/// Whether [e] is a numeric literal.
bool isNumber(Expression e) => switch (bareExpression(e)) {
  IntegerLiteral() || DoubleLiteral() => true,
  _ => false,
};

/// Whether [node] sits in the initializer of a top-level `const` variable.
bool inTopLevelConst(AstNode node) {
  for (AstNode? n = node.parent; n != null; n = n.parent) {
    if (n is TopLevelVariableDeclaration) {
      return n.variables.isConst;
    }
    if (n is FunctionBody ||
        n is ClassMember ||
        n is VariableDeclarationStatement) {
      return false;
    }
  }
  return false;
}

/// Visits every call and constructor node in a unit with its [uiCallee] and
/// arguments.
class CallVisitor extends RecursiveAstVisitor<void> {
  CallVisitor(this.onCall);

  final void Function(AstNode node, String? callee, ArgumentList args) onCall;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    onCall(node, uiCallee(node), node.argumentList);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    onCall(node, uiCallee(node), node.argumentList);
    super.visitInstanceCreationExpression(node);
  }
}

/// Positional arguments of [args].
List<Expression> positionalOf(ArgumentList args) =>
    args.arguments.whereType<Expression>().toList();

/// Named arguments of [args] as name → value.
Map<String, Expression> namedOf(ArgumentList args) => <String, Expression>{
  for (final NamedArgument a in args.arguments.whereType<NamedArgument>())
    a.name.lexeme: a.argumentExpression,
};
