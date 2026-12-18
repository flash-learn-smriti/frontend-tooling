import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

final RegExp _modelDirs = RegExp(
  '/lib/src/(.+/)?(domain/entities|data/models)/',
);
const Set<String> _blocFiles = <String>{'events.dart', 'states.dart'};

bool _isFreezed(ClassDeclaration c) => c.metadata.any(
  (Annotation a) => a.name.name == 'freezed' || a.name.name == 'Freezed',
);

bool _mixesGenerated(ClassDeclaration c) =>
    c.withClause?.mixinTypes.any(
      (NamedType t) => t.name.lexeme == '_\$${c.namePart.typeName.lexeme}',
    ) ??
    false;

/// `smriti/freezed-models`: every class in `domain/entities/`,
/// `data/models/`, a bloc's `events.dart` and `states.dart` is `@freezed`, a
/// sealed union or `abstract class X with _$X`.
class FreezedModelsRule extends StructureRule {
  @override
  String get id => 'smriti/freezed-models';

  @override
  String get guide => 'docs/guides/code_style.md#Models';

  @override
  List<String> get covers => const <String>[
    'smriti/freezed-models',
    r'with _$',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) =>
      isAppLibSource(path) &&
      (_modelDirs.hasMatch(path) ||
          _blocFiles.contains(p.posix.basename(path)));

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final ClassDeclaration c
        in unit!.declarations.whereType<ClassDeclaration>())
      if (!c.namePart.typeName.lexeme.startsWith('_'))
        if (!_isFreezed(c))
          at(
            path,
            unit,
            c,
            '${c.namePart.typeName.lexeme} is not `@freezed`; models, events and states '
            'are freezed sealed unions or `abstract class '
            '${c.namePart.typeName.lexeme} with _\$${c.namePart.typeName.lexeme}`',
          )
        else if (!_mixesGenerated(c) ||
            (c.sealedKeyword == null && c.abstractKeyword == null))
          at(
            path,
            unit,
            c,
            'declare ${c.namePart.typeName.lexeme} as `sealed class` (a union) or '
            '`abstract class` with `_\$${c.namePart.typeName.lexeme}`',
          ),
  ];
}
