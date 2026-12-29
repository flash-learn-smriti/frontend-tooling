import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _usecases = RegExp(
  r'^(apps|packages)/[^/]+/lib/src/(.+/)?domain/usecases/.+\.dart$',
);

/// `smriti/usecase-depth`: a use case holds a rule of its own. Its `execute`
/// is not one forwarded call to a collaborator, and it does not only add an
/// analytics event to one; the bloc calls the repository directly instead.
class UsecaseDepthRule extends StructureRule {
  @override
  String get id => 'smriti/usecase-depth';

  @override
  String get guide => architectureLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/usecase-depth',
    'pass-through use case',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => _usecases.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final List<LintViolation> out = <LintViolation>[];
    for (final ClassDeclaration c
        in unit!.declarations.whereType<ClassDeclaration>()) {
      final String name = c.namePart.typeName.lexeme;
      if (name.startsWith('_')) {
        continue;
      }
      MethodDeclaration? execute;
      for (final MethodDeclaration m
          in c.body.members.whereType<MethodDeclaration>()) {
        if (m.name.lexeme == 'execute') {
          execute = m;
        }
      }
      if (execute == null) {
        continue;
      }
      final Map<String, String?> fields = _instanceFields(c);
      final String? message =
          _forwardMessage(name, execute, fields) ??
          _analyticsMessage(name, execute, fields);
      if (message != null) {
        out.add(
          violation(
            path,
            unit.lineInfo.getLocation(execute.name.offset).lineNumber,
            message,
          ),
        );
      }
    }
    return out;
  }
}

const String _analyticsType = 'AnalyticsInterface';

Map<String, String?> _instanceFields(ClassDeclaration c) => <String, String?>{
  for (final FieldDeclaration f in c.body.members.whereType<FieldDeclaration>())
    if (!f.isStatic)
      for (final VariableDeclaration v in f.fields.variables)
        v.name.lexeme: _typeName(f.fields.type),
};

String? _typeName(TypeAnnotation? t) => t is NamedType ? t.name.lexeme : null;

String? _forwardMessage(
  String name,
  MethodDeclaration execute,
  Map<String, String?> fields,
) {
  final Expression? e = _returnedExpression(execute.body);
  if (e is! MethodInvocation) {
    return null;
  }
  final String? field = _fieldOf(e.target, fields);
  if (field == null) {
    return null;
  }
  final Set<String> params = _paramNames(execute);
  for (final Argument a in e.argumentList.arguments) {
    if (!_passesThrough(_argumentValue(a), params, fields)) {
      return null;
    }
  }
  return '$name.execute only forwards to $field.${e.methodName.name}; call '
      'it from the bloc or cubit and delete the use case';
}

Expression? _argumentValue(Argument a) =>
    a is NamedArgument ? a.argumentExpression : a as Expression?;

bool _passesThrough(
  Expression? v,
  Set<String> params,
  Map<String, String?> fields,
) {
  if (v is Literal) {
    return true;
  }
  if (v is InstanceCreationExpression) {
    return v.isConst;
  }
  if (v is SimpleIdentifier) {
    return params.contains(v.name);
  }
  return v is MethodInvocation &&
      v.argumentList.arguments.isEmpty &&
      _fieldOf(v.target, fields) != null;
}

String? _analyticsMessage(
  String name,
  MethodDeclaration execute,
  Map<String, String?> fields,
) {
  final Set<String> analytics = <String>{
    for (final MapEntry<String, String?> f in fields.entries)
      if (f.value == _analyticsType) f.key,
  };
  final List<String> others = <String>[
    for (final MapEntry<String, String?> f in fields.entries)
      if (f.value != _analyticsType) f.key,
  ];
  if (analytics.isEmpty || others.length != 1) {
    return null;
  }
  final String receiver = others.single;
  final _BodyScan scan = _BodyScan(receiver, analytics)..scan(execute.body);
  if (scan.branches || scan.calls != 1) {
    return null;
  }
  return '$name.execute only adds analytics to $receiver.${scan.method}; '
      'track the event in the repository and delete the use case';
}

String? _fieldOf(Expression? target, Map<String, String?> fields) {
  if (target is SimpleIdentifier && fields.containsKey(target.name)) {
    return target.name;
  }
  if (target is PropertyAccess &&
      target.target is ThisExpression &&
      fields.containsKey(target.propertyName.name)) {
    return target.propertyName.name;
  }
  return null;
}

Set<String> _paramNames(MethodDeclaration execute) => <String>{
  for (final FormalParameter p
      in execute.parameters?.parameters ?? const <FormalParameter>[])
    if (p.name case final Token n) n.lexeme,
};

Expression? _returnedExpression(FunctionBody body) {
  Expression? e;
  if (body is ExpressionFunctionBody) {
    e = body.expression;
  } else if (body is BlockFunctionBody) {
    final List<Statement> statements = body.block.statements;
    if (statements.length == 1 && statements.single is ReturnStatement) {
      e = (statements.single as ReturnStatement).expression;
    }
  }
  return e == null ? null : _unwrap(e);
}

Expression _unwrap(Expression e) {
  if (e is AwaitExpression) {
    return _unwrap(e.expression);
  }
  if (e is ParenthesizedExpression) {
    return _unwrap(e.expression);
  }
  return e;
}

class _BodyScan extends RecursiveAstVisitor<void> {
  _BodyScan(this._receiver, this._analytics);

  final String _receiver;
  final Set<String> _analytics;
  bool branches = false;
  int calls = 0;
  String? method;
  int _closures = 0;

  void scan(AstNode node) => node.accept(this);

  void _branch() {
    if (_closures == 0) {
      branches = true;
    }
  }

  bool _guardsSideEffect(AstNode then, AstNode? otherwise) {
    final _GateScan gate = _GateScan(_receiver, _analytics);
    then.accept(gate);
    otherwise?.accept(gate);
    return gate.sideEffect && !gate.escapes;
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    _closures++;
    super.visitFunctionExpression(node);
    _closures--;
  }

  @override
  void visitIfStatement(IfStatement node) {
    if (!_guardsSideEffect(node.thenStatement, node.elseStatement)) {
      _branch();
    }
    super.visitIfStatement(node);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    _branch();
    super.visitSwitchStatement(node);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    _branch();
    super.visitSwitchExpression(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    _branch();
    super.visitForStatement(node);
  }

  @override
  void visitForElement(ForElement node) {
    _branch();
    super.visitForElement(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    _branch();
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    _branch();
    super.visitDoStatement(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    if (!_guardsSideEffect(node.thenExpression, node.elseExpression)) {
      _branch();
    }
    super.visitConditionalExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (node.operator.lexeme == '??') {
      _branch();
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final Expression? t = node.target;
    if (t is SimpleIdentifier && t.name == _receiver) {
      calls++;
      method = node.methodName.name;
    }
    super.visitMethodInvocation(node);
  }
}

class _GateScan extends RecursiveAstVisitor<void> {
  _GateScan(this._receiver, this._analytics);

  final String _receiver;
  final Set<String> _analytics;
  bool sideEffect = false;
  bool escapes = false;

  @override
  void visitReturnStatement(ReturnStatement node) {
    escapes = true;
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    escapes = true;
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final Expression? t = node.target;
    if (t is SimpleIdentifier && t.name == _receiver) {
      escapes = true;
    }
    if ((t is SimpleIdentifier && _analytics.contains(t.name)) ||
        (t != null && t.toSource().contains('ActivityBus'))) {
      sideEffect = true;
    }
    super.visitMethodInvocation(node);
  }
}
