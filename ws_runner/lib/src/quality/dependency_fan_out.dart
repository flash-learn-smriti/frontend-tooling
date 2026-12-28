import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/quality/context.dart';

const String _rule = 'dependency-fan-out';
const int _limit = 6;

void checkDependencyFanOut(QualityContext context) {
  for (final MapEntry<String, List<String>> library
      in context.libraries.entries) {
    final Map<String, List<MapEntry<String, ExtensionDeclaration>>>
    extensionsByType = <String, List<MapEntry<String, ExtensionDeclaration>>>{};
    for (final String part in library.value) {
      for (final ExtensionDeclaration extension
          in context
              .unit(part)
              .declarations
              .whereType<ExtensionDeclaration>()) {
        final TypeAnnotation? extendedType = extension.onClause?.extendedType;
        if (extension.name?.lexeme.startsWith('_') == true &&
            extendedType is NamedType &&
            extendedType.importPrefix == null) {
          extensionsByType
              .putIfAbsent(
                extendedType.name.lexeme,
                () => <MapEntry<String, ExtensionDeclaration>>[],
              )
              .add(MapEntry<String, ExtensionDeclaration>(part, extension));
        }
      }
    }
    for (final String path in library.value) {
      for (final CompilationUnitMember declaration
          in context.unit(path).declarations) {
        if (declaration is ClassDeclaration) {
          if (_isExcludedClass(declaration)) {
            continue;
          }
          final Set<String> dependencies = <String>{};
          String? reportPath = context.targets.contains(path) ? path : null;
          int? reportOffset = reportPath == null ? null : declaration.offset;
          for (final ClassMember member in declaration.body.members) {
            if (member is ConstructorDeclaration) {
              _addParameters(dependencies, member.parameters);
            } else if (member is MethodDeclaration) {
              final FormalParameterList? parameters = member.parameters;
              if (parameters != null) {
                _addParameters(dependencies, parameters);
              }
            } else if (member is FieldDeclaration && !member.isStatic) {
              final TypeAnnotation? type = member.fields.type;
              if (type != null &&
                  member.fields.variables.any(
                    (VariableDeclaration variable) =>
                        variable.initializer == null,
                  )) {
                _addType(dependencies, type);
              }
            }
          }
          for (final MapEntry<String, ExtensionDeclaration> indexedExtension
              in extensionsByType[declaration.namePart.typeName.lexeme] ??
                  const <MapEntry<String, ExtensionDeclaration>>[]) {
            final ExtensionDeclaration extension = indexedExtension.value;
            final Set<String> extensionDependencies = <String>{};
            for (final ClassMember member in extension.body.members) {
              if (member is MethodDeclaration) {
                final FormalParameterList? parameters = member.parameters;
                if (parameters != null) {
                  _addParameters(extensionDependencies, parameters);
                }
              }
            }
            bool contributesDependencies = false;
            for (final String dependency in extensionDependencies) {
              contributesDependencies |= dependencies.add(dependency);
            }
            if (contributesDependencies &&
                reportPath == null &&
                context.targets.contains(indexedExtension.key)) {
              reportPath = indexedExtension.key;
              reportOffset = extension.offset;
            }
          }
          if (dependencies.length > _limit && reportPath != null) {
            context.report(
              _rule,
              reportPath,
              reportOffset!,
              '${declaration.namePart.toSource()} has ${dependencies.length} distinct behavioral dependencies (limit: $_limit)',
            );
          }
        }
      }
    }
  }
}

bool _isExcludedClass(ClassDeclaration declaration) {
  final String name = declaration.namePart.typeName.lexeme;
  return name.endsWith('Dto') ||
      name.endsWith('DTO') ||
      declaration.extendsClause != null &&
          declaration.extendsClause!.superclass.name.lexeme ==
              'StatelessWidget' ||
      declaration.extendsClause != null &&
          declaration.extendsClause!.superclass.name.lexeme ==
              'StatefulWidget' ||
      declaration.withClause?.mixinTypes.any(
            (NamedType type) => type.name.lexeme.startsWith(r'_$'),
          ) ==
          true;
}

void _addParameters(Set<String> dependencies, FormalParameterList parameters) {
  for (final FormalParameter parameter in parameters.parameters) {
    final TypeAnnotation? type = parameter.type;
    if (type != null) {
      _addType(dependencies, type);
    }
  }
}

void _addType(Set<String> dependencies, TypeAnnotation type) {
  if (type is NamedType &&
      (type.name.lexeme == 'List' ||
          type.name.lexeme.endsWith('Model') ||
          type.name.lexeme.endsWith('Dto') ||
          type.name.lexeme.endsWith('DTO'))) {
    return;
  }
  final String name = type.toSource().replaceAll(RegExp('<.*'), '').trim();
  if (name.isEmpty) {
    return;
  }
  if (<String>{
    'String',
    'int',
    'double',
    'bool',
    'num',
    'Object',
    'dynamic',
    'Widget',
    'BuildContext',
  }.contains(name)) {
    return;
  }
  dependencies.add(name);
}
