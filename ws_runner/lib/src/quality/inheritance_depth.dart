import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkInheritanceDepth(QualityContext context) {
  const String rule = 'inheritance-depth';
  final Map<String, Map<String, _ClassInfo>> classes =
      <String, Map<String, _ClassInfo>>{};
  final Map<String, Map<String, List<String>>> imports =
      <String, Map<String, List<String>>>{};

  for (final MapEntry<String, List<String>> library
      in context.libraries.entries) {
    final Map<String, _ClassInfo> declarations = <String, _ClassInfo>{};
    final Map<String, List<String>> importedLibraries =
        <String, List<String>>{};
    for (final String path in library.value) {
      final CompilationUnit unit = context.unit(path);
      for (final Directive directive in unit.directives) {
        if (directive is ImportDirective) {
          final String? uri = directive.uri.stringValue;
          if (uri == null) {
            continue;
          }
          final String? resolved = context.resolve(path, uri);
          if (resolved != null) {
            importedLibraries
                .putIfAbsent(directive.prefix?.name ?? '', () => <String>[])
                .add(resolved);
          }
        }
      }
      for (final Declaration declaration in unit.declarations) {
        if (declaration is ClassDeclaration) {
          declarations[declaration.namePart.typeName.lexeme] = _ClassInfo(
            declaration,
            path,
            declaration.extendsClause?.superclass.toSource().replaceFirst(
              RegExp(r'<.*$'),
              '',
            ),
          );
        }
      }
    }
    classes[library.key] = declarations;
    imports[library.key] = importedLibraries;
  }

  String? parentLibrary(String library, String name) {
    if (name.contains('.')) {
      final List<String> pieces = name.split('.');
      for (final String target
          in imports[library]?[pieces.first] ?? <String>[]) {
        if (classes[target]?.containsKey(pieces.last) == true) {
          return target;
        }
      }
      return null;
    }
    if (classes[library]?.containsKey(name) == true) {
      return library;
    }
    for (final List<String> importedLibraries
        in imports[library]?.values ?? <List<String>>[]) {
      for (final String imported in importedLibraries) {
        if (classes[imported]?.containsKey(name) == true) {
          return imported;
        }
      }
    }
    return null;
  }

  int depth(String library, String className, Set<String> visiting) {
    final String key = '$library::$className';
    if (!visiting.add(key)) {
      return 0;
    }
    final _ClassInfo? info = classes[library]?[className];
    final String? parentName = info?.parent;
    if (parentName == null) {
      visiting.remove(key);
      return 0;
    }
    final String? parent = parentLibrary(library, parentName);
    if (parent == null) {
      visiting.remove(key);
      return 0;
    }
    final String parentKey = '$parent::${parentName.split('.').last}';
    final int result = visiting.contains(parentKey)
        ? 0
        : 1 + depth(parent, parentName.split('.').last, visiting);
    visiting.remove(key);
    return result;
  }

  for (final MapEntry<String, Map<String, _ClassInfo>> library
      in classes.entries) {
    for (final MapEntry<String, _ClassInfo> entry in library.value.entries) {
      final int count = depth(library.key, entry.key, <String>{});
      if (count <= 3) {
        continue;
      }
      final String path = entry.value.path;
      final String targetPath = context.targets.contains(path)
          ? path
          : context.libraries[library.key]!.firstWhere(
              context.targets.contains,
              orElse: () => '',
            );
      if (targetPath.isNotEmpty) {
        context.report(
          rule,
          targetPath,
          entry.value.node.offset,
          '${entry.key} has inheritance depth $count (limit 3)',
        );
      }
    }
  }
}

class _ClassInfo {
  const _ClassInfo(this.node, this.path, this.parent);

  final ClassDeclaration node;
  final String path;
  final String? parent;
}
