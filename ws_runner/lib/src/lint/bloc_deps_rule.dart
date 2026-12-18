import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

bool _isRepository(TypeAnnotation? t) =>
    t is NamedType &&
    (t.name.lexeme.endsWith('Repository') ||
        t.name.lexeme.endsWith('RepositoryInterface'));

/// `smriti/bloc-deps`: no bloc or cubit constructor takes a repository; it
/// takes use cases.
class BlocDepsRule extends StructureRule {
  @override
  String get id => 'smriti/bloc-deps';

  @override
  String get guide => stateLintGuide;
  @override
  List<String> get covers => const <String>[
    'smriti/bloc-deps',
    'blocs and cubits take use',
    'never repositories',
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
  ]) {
    if (!source.contains('Repository')) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (final ClassDeclaration c
        in unit!.declarations.whereType<ClassDeclaration>()) {
      if (!isBlocClass(c)) {
        continue;
      }
      final Map<String, TypeAnnotation?> fields = <String, TypeAnnotation?>{
        for (final FieldDeclaration f
            in c.body.members.whereType<FieldDeclaration>())
          for (final VariableDeclaration v in f.fields.variables)
            v.name.lexeme: f.fields.type,
      };
      for (final ConstructorDeclaration k
          in c.body.members.whereType<ConstructorDeclaration>()) {
        for (final FormalParameter param in k.parameters.parameters) {
          final TypeAnnotation? type =
              param.type ??
              (param is FieldFormalParameter
                  ? fields[param.name.lexeme]
                  : null);
          if (_isRepository(type)) {
            out.add(
              at(
                path,
                unit,
                param,
                '${c.namePart.typeName.lexeme} takes `$type`; blocs and cubits take use '
                'cases, never repositories',
              ),
            );
          }
        }
      }
    }
    return out;
  }
}
