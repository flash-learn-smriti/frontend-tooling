import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/quality/context.dart';

const String _rule = 'dependency-fan-out';
const int _limit = 6;

void checkDependencyFanOut(QualityContext context) {
  for (final MapEntry<String, List<String>> library
      in context.libraries.entries) {
    _checkLibrary(context, library.value);
  }
}

void _checkLibrary(QualityContext context, List<String> parts) {
  final Map<String, List<MapEntry<String, ExtensionDeclaration>>> extensions =
      _indexExtensions(context, parts);
  for (final String path in parts) {
    for (final CompilationUnitMember declaration
        in context.unit(path).declarations) {
      if (declaration is ClassDeclaration && !_isExcludedClass(declaration)) {
        _checkClass(context, path, declaration, extensions);
      }
    }
  }
}

Map<String, List<MapEntry<String, ExtensionDeclaration>>> _indexExtensions(
  QualityContext context,
  List<String> parts,
) {
  final Map<String, List<MapEntry<String, ExtensionDeclaration>>> result =
      <String, List<MapEntry<String, ExtensionDeclaration>>>{};
  for (final String path in parts) {
    for (final ExtensionDeclaration extension
        in context.unit(path).declarations.whereType<ExtensionDeclaration>()) {
      final TypeAnnotation? extendedType = extension.onClause?.extendedType;
      if (extension.name?.lexeme.startsWith('_') == false ||
          extendedType is! NamedType ||
          extendedType.importPrefix != null) {
        continue;
      }
      result
          .putIfAbsent(
            extendedType.name.lexeme,
            () => <MapEntry<String, ExtensionDeclaration>>[],
          )
          .add(MapEntry<String, ExtensionDeclaration>(path, extension));
    }
  }
  return result;
}

void _checkClass(
  QualityContext context,
  String path,
  ClassDeclaration declaration,
  Map<String, List<MapEntry<String, ExtensionDeclaration>>> extensions,
) {
  final Set<String> dependencies = <String>{};
  String? reportPath = context.targets.contains(path) ? path : null;
  int? reportOffset = reportPath == null ? null : declaration.offset;
  _addClassDependencies(dependencies, declaration);
  for (final MapEntry<String, ExtensionDeclaration> entry
      in extensions[declaration.namePart.typeName.lexeme] ??
          const <MapEntry<String, ExtensionDeclaration>>[]) {
    if (!_addExtensionDependencies(dependencies, entry.value) ||
        reportPath != null ||
        !context.targets.contains(entry.key)) {
      continue;
    }
    reportPath = entry.key;
    reportOffset = entry.value.offset;
  }
  if (dependencies.length <= _limit || reportPath == null) {
    return;
  }
  context.report(
    _rule,
    reportPath,
    reportOffset!,
    '${declaration.namePart.toSource()} has ${dependencies.length} distinct behavioral dependencies (limit: $_limit)',
  );
}

void _addClassDependencies(
  Set<String> dependencies,
  ClassDeclaration declaration,
) {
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
            (VariableDeclaration variable) => variable.initializer == null,
          )) {
        _addType(dependencies, type);
      }
    }
  }
}

bool _addExtensionDependencies(
  Set<String> dependencies,
  ExtensionDeclaration extension,
) {
  final int before = dependencies.length;
  for (final ClassMember member in extension.body.members) {
    if (member is MethodDeclaration && member.parameters != null) {
      _addParameters(dependencies, member.parameters!);
    }
  }
  return dependencies.length != before;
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
  if (type is NamedType && _isValueType(type)) {
    return;
  }
  final String name = _dependencyName(type);
  if (name.isNotEmpty && !_ignoredDependencyNames.contains(name)) {
    dependencies.add(name);
  }
}

const Set<String> _ignoredDependencyNames = <String>{
  'String',
  'int',
  'double',
  'bool',
  'num',
  'Object',
  'dynamic',
  'Widget',
  'BuildContext',
};

bool _isValueType(NamedType type) {
  final String name = type.name.lexeme;
  return name == 'List' ||
      name.endsWith('Model') ||
      name.endsWith('Dto') ||
      name.endsWith('DTO');
}

String _dependencyName(TypeAnnotation type) {
  final String source = type.toSource().replaceAll(RegExp('<.*'), '').trim();
  return source.endsWith('?') ? source.substring(0, source.length - 1) : source;
}
