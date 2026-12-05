import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/usecase_shape_rule.dart';

final RegExp _domain = RegExp(
  r'^(apps|packages)/[^/]+/lib/src/(.+/)?domain/.+\.dart$',
);

/// `smriti/repository-either`: every public method of a
/// `…RepositoryInterface` in a domain layer returns `Either<Failure, T>`, a
/// `Future`/`Stream` of it, or `void` for fire-and-forget.
///
/// ponytail: infra packages without a domain layer (`storage`, `network`)
/// keep `Option` and plain returns on their interfaces.
class RepositoryEitherRule extends StructureRule {
  @override
  String get id => 'smriti/repository-either';

  @override
  String get guide => architectureLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/repository-either',
    'RepositoryInterface',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => _domain.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('RepositoryInterface')) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (final ClassDeclaration c
        in unit!.declarations.whereType<ClassDeclaration>()) {
      if (!c.namePart.typeName.lexeme.endsWith('RepositoryInterface')) {
        continue;
      }
      for (final MethodDeclaration m
          in c.body.members.whereType<MethodDeclaration>()) {
        if (m.isStatic || m.isSetter || m.name.lexeme.startsWith('_')) {
          continue;
        }
        final TypeAnnotation? t = m.returnType;
        if (isVoid(t) || isEitherResult(t)) {
          continue;
        }
        out.add(
          at(
            path,
            unit,
            m,
            '${c.namePart.typeName.lexeme}.${m.name.lexeme} returns `${t ?? 'dynamic'}`; '
            'return `Either<Failure, T>`, a Future/Stream of it, or `void`',
          ),
        );
      }
    }
    return out;
  }
}
