import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/structure.dart';

/// The guide section the naming rules enforce.
const String namingLintGuide = 'docs/guides/code_style.md#Naming';

/// The guide section the file- and function-shape rules enforce.
const String layoutLintGuide =
    'docs/guides/code_style.md#File and widget layout';

final RegExp _wordBreak = RegExp(
  '(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])',
);

/// [name] in snake_case: `DeckPage` → `deck_page`, `HTTPClient` → `http_client`.
String snakeCase(String name) => name
    .replaceAll(RegExp('^_+'), '')
    .split(_wordBreak)
    .map((String w) => w.toLowerCase())
    .join('_');

/// The name of a top-level class, mixin, enum or extension type, or `null`
/// for any other declaration.
String? typeNameOf(CompilationUnitMember d) => switch (d) {
  ClassDeclaration() => d.namePart.typeName.lexeme,
  MixinDeclaration() => d.name.lexeme,
  EnumDeclaration() => d.namePart.typeName.lexeme,
  ExtensionTypeDeclaration() => d.namePart.typeName.lexeme,
  _ => null,
};

/// Whether [name] is public.
bool isPublicName(String name) => !name.startsWith('_');

/// The supertypes [d] names in its `extends`, `with`, `implements` and `on`
/// clauses.
Set<String> supertypesOf(CompilationUnitMember d) {
  final List<NamedType> types = switch (d) {
    ClassDeclaration() => <NamedType>[
      ?d.extendsClause?.superclass,
      ...?d.withClause?.mixinTypes,
      ...?d.implementsClause?.interfaces,
    ],
    MixinDeclaration() => <NamedType>[
      ...?d.onClause?.superclassConstraints,
      ...?d.implementsClause?.interfaces,
    ],
    EnumDeclaration() => <NamedType>[
      ...?d.withClause?.mixinTypes,
      ...?d.implementsClause?.interfaces,
    ],
    ExtensionTypeDeclaration() => <NamedType>[
      ...?d.implementsClause?.interfaces,
    ],
    _ => const <NamedType>[],
  };
  return <String>{for (final NamedType t in types) t.name.lexeme};
}

/// Whether [d] is a class the analyzer cannot extend outside its library:
/// `sealed`, or `@freezed`.
bool isClosedFamily(CompilationUnitMember d) =>
    d is ClassDeclaration &&
    (d.sealedKeyword != null ||
        d.metadata.any(
          (Annotation a) =>
              a.name.name == 'freezed' || a.name.name == 'Freezed',
        ));

/// Whether [c] is a widget: it extends a `…Widget`.
bool isWidgetClass(ClassDeclaration c) =>
    superclassOf(c)?.endsWith('Widget') ?? false;

/// The number of lines in [source], as `wc -l` counts them.
int lineCount(String source) {
  if (source.isEmpty) {
    return 0;
  }
  final int breaks = '\n'.allMatches(source).length;
  return source.endsWith('\n') ? breaks : breaks + 1;
}
