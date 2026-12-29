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
  final Map<String, ClassDeclaration> classes = _classesByName(
    context,
    library.value,
  );
  final _MethodTally tally = _MethodTally(context);
  for (final String path in library.value) {
    for (final CompilationUnitMember declaration
        in context.unit(path).declarations) {
      if (declaration is ClassDeclaration && !_excluded(declaration)) {
        tally.addMethods(
          declaration.namePart.typeName.lexeme,
          path,
          declaration.body.members,
        );
      } else if (declaration is ExtensionDeclaration) {
        _tallyExtension(tally, classes, path, declaration);
      }
    }
  }
  for (final MapEntry<String, int> entry in tally.totals.entries) {
    final String? path = tally.firstPath[entry.key];
    if (entry.value > limit && path != null) {
      context.report(
        'weighted-methods',
        path,
        tally.firstOffset[entry.key]!,
        '${entry.key} has weighted method complexity ${entry.value} (> $limit)',
      );
    }
  }
}

Map<String, ClassDeclaration> _classesByName(
  QualityContext context,
  List<String> paths,
) {
  final Map<String, ClassDeclaration> classes = <String, ClassDeclaration>{};
  for (final String path in paths) {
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
  return classes;
}

void _tallyExtension(
  _MethodTally tally,
  Map<String, ClassDeclaration> classes,
  String path,
  ExtensionDeclaration declaration,
) {
  if (!_isPrivateOrUnnamed(declaration)) {
    return;
  }
  final String? name = _localExtendedName(declaration);
  final ClassDeclaration? localClass = name == null ? null : classes[name];
  if (name == null || localClass == null || _excluded(localClass)) {
    return;
  }
  tally.addMethods(name, path, declaration.body.members);
}

bool _isPrivateOrUnnamed(ExtensionDeclaration declaration) {
  final String? name = declaration.name?.lexeme;
  return name == null || name.startsWith('_');
}

String? _localExtendedName(ExtensionDeclaration declaration) {
  final TypeAnnotation? type = declaration.onClause?.extendedType;
  if (type is! NamedType || type.importPrefix != null) {
    return null;
  }
  return type.name.lexeme;
}

class _MethodTally {
  _MethodTally(this._context);

  final QualityContext _context;
  final Map<String, int> totals = <String, int>{};
  final Map<String, String> firstPath = <String, String>{};
  final Map<String, int> firstOffset = <String, int>{};

  void addMethods(String name, String path, Iterable<ClassMember> members) {
    for (final ClassMember member in members) {
      if (member is MethodDeclaration && member.body is! EmptyFunctionBody) {
        _add(name, path, member);
      }
    }
  }

  void _add(String name, String path, MethodDeclaration method) {
    totals[name] = (totals[name] ?? 0) + cyclomaticComplexity(method);
    if (_context.targets.contains(path)) {
      firstPath.putIfAbsent(name, () => path);
      firstOffset.putIfAbsent(name, () => method.offset);
    }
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
