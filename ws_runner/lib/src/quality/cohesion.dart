import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkCohesion(QualityContext context) {
  for (final MapEntry<String, List<String>> library
      in context.libraries.entries) {
    final List<String> paths = library.value;
    final Map<String, List<MapEntry<String, ExtensionDeclaration>>>
    extensionsByType = <String, List<MapEntry<String, ExtensionDeclaration>>>{};
    for (final String path in paths) {
      for (final ExtensionDeclaration extension
          in context
              .unit(path)
              .declarations
              .whereType<ExtensionDeclaration>()) {
        final TypeAnnotation? extendedType = extension.onClause?.extendedType;
        if ((extension.name == null ||
                extension.name!.lexeme.startsWith('_')) &&
            extendedType is NamedType &&
            extendedType.importPrefix == null) {
          extensionsByType
              .putIfAbsent(
                extendedType.name.lexeme,
                () => <MapEntry<String, ExtensionDeclaration>>[],
              )
              .add(MapEntry<String, ExtensionDeclaration>(path, extension));
        }
      }
    }
    for (final String declarationPath in paths) {
      for (final ClassDeclaration declaration
          in context
              .unit(declarationPath)
              .declarations
              .whereType<ClassDeclaration>()) {
        final String name = declaration.namePart.typeName.lexeme;
        final String? superclass =
            declaration.extendsClause?.superclass.name.lexeme;
        if (_isExcludedClass(declaration, name, superclass)) {
          continue;
        }
        final List<_Method> methods = <_Method>[];
        final Set<String> fields = <String>{};
        void addMembers(Iterable<ClassMember> members, String path) {
          for (final ClassMember member in members) {
            if (member is FieldDeclaration && member.isStatic != true) {
              fields.addAll(
                member.fields.variables.map(
                  (VariableDeclaration variable) => variable.name.lexeme,
                ),
              );
            } else if (member is MethodDeclaration &&
                member.isStatic != true &&
                member.body is! EmptyFunctionBody) {
              methods.add(_Method(member.name.lexeme, member.body, path));
            }
          }
        }

        addMembers(declaration.body.members, declarationPath);
        for (final MapEntry<String, ExtensionDeclaration> extension
            in extensionsByType[name] ??
                const <MapEntry<String, ExtensionDeclaration>>[]) {
          addMembers(extension.value.body.members, extension.key);
        }
        if (fields.isEmpty || methods.length < 5) {
          continue;
        }
        final List<Set<String>> identifiers = methods
            .map((_Method method) => _identifiers(method.body))
            .toList();
        final List<Set<int>> graph = List<Set<int>>.generate(
          methods.length,
          (_) => <int>{},
        );
        for (int i = 0; i < methods.length; i++) {
          for (int j = i + 1; j < methods.length; j++) {
            if (identifiers[i]
                    .intersection(identifiers[j])
                    .any(fields.contains) ||
                identifiers[i].contains(methods[j].name) ||
                identifiers[j].contains(methods[i].name)) {
              graph[i].add(j);
              graph[j].add(i);
            }
          }
        }
        int groups = 0;
        final Set<int> seen = <int>{};
        for (int i = 0; i < methods.length; i++) {
          if (!seen.add(i)) {
            continue;
          }
          groups++;
          final List<int> pending = <int>[i];
          while (pending.isNotEmpty) {
            for (final int next in graph[pending.removeLast()]) {
              if (seen.add(next)) {
                pending.add(next);
              }
            }
          }
        }
        if (groups >= 2) {
          final _Method? contributor = methods.cast<_Method?>().firstWhere(
            (_Method? method) =>
                method != null && context.targets.contains(method.path),
            orElse: () => null,
          );
          final String? reportPath = context.targets.contains(declarationPath)
              ? declarationPath
              : contributor?.path;
          if (reportPath != null) {
            context.report(
              'cohesion',
              reportPath,
              reportPath == declarationPath
                  ? declaration.offset
                  : contributor!.body.offset,
              'Class $name has $groups disconnected method groups (limit: 1)',
            );
          }
        }
      }
    }
  }
}

bool _isExcludedClass(
  ClassDeclaration declaration,
  String name,
  String? superclass,
) =>
    declaration.metadata.any(
      (Annotation annotation) =>
          annotation.name.name.toLowerCase() == 'freezed',
    ) ||
    name.toLowerCase().endsWith('dto') ||
    superclass == 'StatelessWidget' ||
    superclass == 'StatefulWidget' ||
    superclass == 'Widget' ||
    superclass == 'State';

Set<String> _identifiers(AstNode body) {
  final _IdentifierVisitor visitor = _IdentifierVisitor();
  body.accept(visitor);
  return visitor.names;
}

class _IdentifierVisitor extends RecursiveAstVisitor<void> {
  final Set<String> names = <String>{};
  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    names.add(node.name);
    super.visitSimpleIdentifier(node);
  }
}

class _Method {
  const _Method(this.name, this.body, this.path);
  final String name;
  final AstNode body;
  final String path;
}
