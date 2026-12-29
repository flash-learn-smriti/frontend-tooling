import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkInheritanceDepth(QualityContext context) {
  const String rule = 'inheritance-depth';
  final Map<String, Map<String, _ClassInfo>> classes =
      <String, Map<String, _ClassInfo>>{};
  final Map<String, List<LibraryImport>> imports =
      <String, List<LibraryImport>>{};

  for (final MapEntry<String, List<String>> library
      in context.libraries.entries) {
    final Map<String, _ClassInfo> declarations = <String, _ClassInfo>{};
    final List<LibraryImport> importedLibraries = <LibraryImport>[];
    for (final String path in library.value) {
      _collectFile(context, path, declarations, importedLibraries);
    }
    classes[library.key] = declarations;
    imports[library.key] = importedLibraries;
  }

  String? declaringLibrary(String library, String name, Set<String> seen) {
    if (!seen.add(library)) {
      return null;
    }
    if (classes[library]?.containsKey(name) == true) {
      return library;
    }
    for (final ExportDirective directive
        in context.unit(library).directives.whereType<ExportDirective>()) {
      if (!directive.exposes(name)) {
        continue;
      }
      for (final String path in context.resolveDirective(library, directive)) {
        final String? found = declaringLibrary(path, name, seen);
        if (found != null) {
          return found;
        }
      }
    }
    return null;
  }

  String? parentLibrary(String library, String name) {
    final List<String> pieces = name.split('.');
    final String prefix = pieces.length == 1 ? '' : pieces.first;
    if (prefix.isEmpty && classes[library]?.containsKey(name) == true) {
      return library;
    }
    for (final LibraryImport imported in imports[library]!) {
      if (imported.prefix != prefix || !imported.exposes(pieces.last)) {
        continue;
      }
      final String? found = declaringLibrary(
        imported.path,
        pieces.last,
        <String>{},
      );
      if (found != null) {
        return found;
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
      context.report(
        rule,
        entry.value.path,
        entry.value.node.offset,
        '${entry.key} has inheritance depth $count (limit 3)',
      );
    }
  }
}

void _collectFile(
  QualityContext context,
  String path,
  Map<String, _ClassInfo> declarations,
  List<LibraryImport> importedLibraries,
) {
  final CompilationUnit unit = context.unit(path);
  importedLibraries.addAll(context.imports(path, unit));
  for (final Declaration declaration in unit.declarations) {
    if (declaration is ClassDeclaration) {
      declarations[declaration.namePart.typeName.lexeme] = _ClassInfo(
        declaration,
        path,
        _parentName(declaration),
      );
    }
  }
}

String? _parentName(ClassDeclaration declaration) => declaration
    .extendsClause
    ?.superclass
    .toSource()
    .replaceFirst(RegExp(r'<.*$'), '');

class _ClassInfo {
  const _ClassInfo(this.node, this.path, this.parent);

  final ClassDeclaration node;
  final String path;
  final String? parent;
}
