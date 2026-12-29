import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _repositories = RegExp(
  r'^(apps|packages)/[^/]+/lib/(.+/)?domain/repositories/.+\.dart$',
);

/// `smriti/repository-interface-suffix`: a public abstract or interface
/// class under `domain/repositories/` ends in `RepositoryInterface`; a
/// `@freezed` or `sealed` value class is not a contract.
class RepositoryInterfaceSuffixRule extends StructureRule {
  RepositoryInterfaceSuffixRule()
    : super(
        id: 'smriti/repository-interface-suffix',
        guide: namingLintGuide,
        covers: const <String>[
          'smriti/repository-interface-suffix',
          'is a repository contract',
          'RepositoryInterface',
        ],
        needsUnit: true,
      );

  @override
  bool appliesTo(String path) => _repositories.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final ClassDeclaration c
        in unit!.declarations.whereType<ClassDeclaration>())
      if (_isContract(c) &&
          !c.namePart.typeName.lexeme.endsWith('RepositoryInterface'))
        at(
          path,
          unit,
          c,
          '${c.namePart.typeName.lexeme} is a repository contract; name it '
          '`<Name>RepositoryInterface`',
        ),
  ];
}

bool _isContract(ClassDeclaration c) =>
    isPublicName(c.namePart.typeName.lexeme) &&
    _isAbstractOrInterface(c) &&
    !isClosedFamily(c);

bool _isAbstractOrInterface(ClassDeclaration c) =>
    c.abstractKeyword != null || c.interfaceKeyword != null;
