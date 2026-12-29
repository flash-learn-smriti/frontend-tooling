import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _usecases = RegExp(
  r'^(apps|packages)/[^/]+/lib/src/(.+/)?domain/usecases/.+\.dart$',
);

/// Whether [t] is `Either<Failure, …>`: a Left type that names a failure
/// (`Failure`, `SyncFailureEnum`, …).
bool isFailureEither(TypeAnnotation? t) {
  if (t is! NamedType || t.name.lexeme != 'Either') {
    return false;
  }
  final List<TypeAnnotation> args =
      t.typeArguments?.arguments ?? const <TypeAnnotation>[];
  return args.length == 2 &&
      args.first is NamedType &&
      (args.first as NamedType).name.lexeme.contains('Failure');
}

/// Whether [t] is `Either<Failure, …>` or a `Future`/`FutureOr`/`Stream` of
/// one.
bool isEitherResult(TypeAnnotation? t) {
  if (isFailureEither(t)) {
    return true;
  }
  if (t is! NamedType ||
      !const <String>{'Future', 'FutureOr', 'Stream'}.contains(t.name.lexeme)) {
    return false;
  }
  final List<TypeAnnotation> args =
      t.typeArguments?.arguments ?? const <TypeAnnotation>[];
  return args.length == 1 && isFailureEither(args.single);
}

/// Whether [t] is `void` or `Future<void>`.
bool isVoid(TypeAnnotation? t) {
  if (t is! NamedType) {
    return false;
  }
  if (t.name.lexeme == 'void') {
    return true;
  }
  final List<TypeAnnotation> args =
      t.typeArguments?.arguments ?? const <TypeAnnotation>[];
  return t.name.lexeme == 'Future' &&
      args.length == 1 &&
      args.single is NamedType &&
      (args.single as NamedType).name.lexeme == 'void';
}

/// `smriti/usecase-shape`: a class under `domain/usecases/` has exactly one
/// public method, `execute`, returning `Either<Failure, T>`, a
/// `Future`/`Stream` of it, or `void`/`Future<void>` for fire-and-forget.
class UsecaseShapeRule extends StructureRule {
  @override
  String get id => 'smriti/usecase-shape';

  @override
  String get guide => architectureLintGuide;
  @override
  List<String> get covers => const <String>[
    'smriti/usecase-shape',
    'use case has one public method',
    'has no execute method',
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
      if (!c.namePart.typeName.lexeme.startsWith('_')) {
        out.addAll(_classViolations(path, unit, c));
      }
    }
    return out;
  }

  List<LintViolation> _classViolations(
    String path,
    CompilationUnit unit,
    ClassDeclaration c,
  ) {
    final String name = c.namePart.typeName.lexeme;
    final List<LintViolation> out = <LintViolation>[];
    MethodDeclaration? execute;
    for (final MethodDeclaration m in _publicInstanceMethods(c)) {
      if (m.name.lexeme == 'execute') {
        execute = m;
      } else {
        out.add(_extraMethodViolation(path, unit, name, m));
      }
    }
    final LintViolation? executeViolation = _executeViolation(
      path,
      unit,
      c,
      execute,
    );
    if (executeViolation != null) {
      out.add(executeViolation);
    }
    return out;
  }

  LintViolation _extraMethodViolation(
    String path,
    CompilationUnit unit,
    String name,
    MethodDeclaration m,
  ) => at(
    path,
    unit,
    m,
    '$name.${m.name.lexeme} is public; a use case has one public '
    'method, `execute` — make it private or a use case of its own',
  );

  LintViolation? _executeViolation(
    String path,
    CompilationUnit unit,
    ClassDeclaration c,
    MethodDeclaration? execute,
  ) {
    final String name = c.namePart.typeName.lexeme;
    if (execute == null) {
      return at(path, unit, c, '$name has no `execute` method');
    }
    if (_returnsAllowed(execute.returnType)) {
      return null;
    }
    return at(
      path,
      unit,
      execute,
      '$name.execute returns `${execute.returnType ?? 'dynamic'}`; '
      'return `Either<Failure, T>`, a Future/Stream of it, or `void`/`Future<void>`',
    );
  }
}

bool _returnsAllowed(TypeAnnotation? t) => isEitherResult(t) || isVoid(t);

List<MethodDeclaration> _publicInstanceMethods(ClassDeclaration c) =>
    <MethodDeclaration>[
      for (final MethodDeclaration m
          in c.body.members.whereType<MethodDeclaration>())
        if (_isInstanceMethod(m) && !m.name.lexeme.startsWith('_')) m,
    ];

bool _isInstanceMethod(MethodDeclaration m) =>
    !m.isGetter && !m.isSetter && !m.isStatic && !m.isOperator;
