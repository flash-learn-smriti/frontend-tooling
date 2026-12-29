import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/cyclomatic_complexity.dart';

void checkWeightedMethods(QualityContext context) {
  const int limit = 50;
  for (final MapEntry<String, List<String>> library
      in context.libraries.entries) {
    _checkLibrary(context, library, limit);
  }
}

void _checkLibrary(
  QualityContext context,
  MapEntry<String, List<String>> library,
  int limit,
) {
  final Map<String, ClassDeclaration> classes = <String, ClassDeclaration>{};
  for (final String path in library.value) {
    for (final CompilationUnitMember declaration
        in context.unit(path).declarations) {
      if (declaration is ClassDeclaration) {
        classes.putIfAbsent(
          declaration.namePart.typeName.lexeme,
          () => declaration,
        );
      }
    }
  }
  final Map<String, int> totals = <String, int>{};
  final Map<String, String> firstPath = <String, String>{};
  final Map<String, int> firstOffset = <String, int>{};
  for (final String path in library.value) {
    for (final CompilationUnitMember declaration
        in context.unit(path).declarations) {
      if (declaration is ClassDeclaration) {
        final String name = declaration.namePart.typeName.lexeme;
        if (!_excluded(declaration)) {
          for (final ClassMember member in declaration.body.members) {
            if (member is MethodDeclaration &&
                member.body is! EmptyFunctionBody) {
              _add(
                name,
                path,
                member,
                context.targets.contains(path),
                totals,
                firstPath,
                firstOffset,
              );
            }
          }
        }
      } else if (declaration is ExtensionDeclaration &&
          declaration.name?.lexeme.startsWith('_') != false) {
        final TypeAnnotation? type = declaration.onClause?.extendedType;
        final String? name = type is NamedType && type.importPrefix == null
            ? type.name.lexeme
            : null;
        final ClassDeclaration? localClass = name == null
            ? null
            : classes[name];
        if (name != null && localClass != null && !_excluded(localClass)) {
          for (final ClassMember member in declaration.body.members) {
            if (member is MethodDeclaration &&
                member.body is! EmptyFunctionBody) {
              _add(
                name,
                path,
                member,
                context.targets.contains(path),
                totals,
                firstPath,
                firstOffset,
              );
            }
          }
        }
      }
    }
  }
  for (final MapEntry<String, int> entry in totals.entries) {
    final String? path = firstPath[entry.key];
    if (entry.value > limit && path != null) {
      context.report(
        'weighted-methods',
        path,
        firstOffset[entry.key]!,
        '${entry.key} has weighted method complexity ${entry.value} (> $limit)',
      );
    }
  }
}

void _add(
  String name,
  String path,
  MethodDeclaration method,
  bool targeted,
  Map<String, int> totals,
  Map<String, String> firstPath,
  Map<String, int> firstOffset,
) {
  totals[name] = (totals[name] ?? 0) + cyclomaticComplexity(method);
  if (targeted) {
    firstPath.putIfAbsent(name, () => path);
    firstOffset.putIfAbsent(name, () => method.offset);
  }
}

bool _excluded(ClassDeclaration node) {
  final String name = node.namePart.typeName.lexeme;
  return name.endsWith('Widget') ||
      name.endsWith('View') ||
      name.endsWith('Page') ||
      name.endsWith('Screen') ||
      name.endsWith('Model') ||
      node.metadata.any(
        (Annotation annotation) =>
            annotation.name.name.toLowerCase().contains('freezed'),
      );
}
