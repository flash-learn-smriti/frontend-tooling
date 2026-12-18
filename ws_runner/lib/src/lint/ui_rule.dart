import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _presentation = RegExp(
  r'^(apps|packages)/[^/]+/lib/(.+/)?presentation/.+\.dart$',
);
final RegExp _designWidgets = RegExp(
  r'^packages/design/lib/src/widgets/.+\.dart$',
);
final RegExp _appLib = RegExp(r'^(apps|packages)/[^/]+/lib/.+\.dart$');

/// The guide section every hard-coded-value rule enforces.
const String uiLintGuide = 'docs/guides/design_system.md#Lint rules';

/// Whether the root-relative [path] is UI code: a member's
/// `lib/**/presentation/**` or `design`'s widgets. `design`'s theme and
/// `core`'s `UiConfig` are where the values live, so they are out.
bool isUiSource(String path) =>
    _presentation.hasMatch(path) || _designWidgets.hasMatch(path);

/// Whether the root-relative [path] is Dart under an app's or a package's
/// `lib/`.
bool isAppLibSource(String path) => _appLib.hasMatch(path);

/// A rule over parsed Dart that reports at a node's line.
abstract class AstLintRule extends LintRule {
  @override
  bool get needsUnit => true;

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
  @override
  String get guide => uiLintGuide;

  @override
  bool appliesTo(String path) => isUiSource(path);
}

/// The name a call or constructor node invokes, import prefix dropped:
/// `f` for `f(…)`, `Foo` for `Foo(…)` and `const Foo(…)`, `Foo.of` for
/// `Foo.of(…)`, `const Foo.of(…)` and `m.Foo.of(…)`, `x.f` is `null`.
String? uiCallee(AstNode n) {
  switch (n) {
    case MethodInvocation(
      :final Expression? target,
      :final SimpleIdentifier methodName,
    ):
      if (target == null) {
        return methodName.name;
      }
      final String? owner = switch (target) {
        SimpleIdentifier(:final String name) => name,
        PrefixedIdentifier(:final SimpleIdentifier identifier) =>
          identifier.name,
        _ => null,
      };
      return owner != null && _isTypeName(owner)
          ? '$owner.${methodName.name}'
          : null;
    case InstanceCreationExpression(:final ConstructorName constructorName):
      final NamedType type = constructorName.type;
      final String name = type.name.lexeme;
      final String? ctor = constructorName.name?.name;
      if (ctor != null) {
        return '$name.$ctor';
      }
      final String? prefix = type.importPrefix?.name.lexeme;
      return prefix != null && _isTypeName(prefix) ? '$prefix.$name' : name;
    default:
      return null;
  }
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
