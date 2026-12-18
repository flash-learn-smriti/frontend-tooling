import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/enum-suffix`: every enum under an app's or a package's `lib/`
/// ends in `Enum`.
class EnumSuffixRule extends StructureRule {
  @override
  String get id => 'smriti/enum-suffix';

  @override
  String get guide => namingLintGuide;
  @override
  List<String> get covers => const <String>[
    'smriti/enum-suffix',
    'enum suffix',
    'ends in Enum',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final EnumDeclaration e
        in unit!.declarations.whereType<EnumDeclaration>())
      if (!e.namePart.typeName.lexeme.endsWith('Enum'))
        at(
          path,
          unit,
          e,
          'rename enum ${e.namePart.typeName.lexeme} to '
          '${e.namePart.typeName.lexeme}Enum',
        ),
  ];
}
