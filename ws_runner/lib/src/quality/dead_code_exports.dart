import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/dead_code_references.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

// quality-ignore: dependency-fan-out — DeadCodeExports reads analyzer export and conditional-import directives, and its parameters are those types

/// Roots that come from exports and from conditional imports: a symbol a
/// library exports, or one a conditional branch may select, is used.
class DeadCodeExports {
  DeadCodeExports(this._roots);

  final DeadCodeReferences _roots;
  final Set<DeadCodeId> _exported = <DeadCodeId>{};
  final Map<String, LibraryElement> _libraries = <String, LibraryElement>{};
  final List<(String, NamespaceDirective)> _branches =
      <(String, NamespaceDirective)>[];

  void addBranches(
    ResolvedUnitResult result,
    String path, {
    required HostFiles files,
  }) {
    _libraries[result.path] = result.libraryElement;
    for (final NamespaceDirective directive
        in result.unit.directives.whereType<NamespaceDirective>()) {
      if (directive.configurations.isEmpty) {
        continue;
      }
      for (final StringLiteral literal in <StringLiteral>[
        directive.uri,
        for (final Configuration config in directive.configurations) config.uri,
      ]) {
        final Uri uri = result.libraryElement.uri.resolve(
          literal.stringValue ?? '',
        );
        if (uri.isScheme('dart')) {
          continue;
        }
        final String? target = result.session.uriConverter.uriToPath(uri);
        if (target == null || !files.file(target).existsSync()) {
          throw FormatException(
            '$deadCodeRule: $path has a conditional branch that cannot be resolved: ${literal.stringValue}',
          );
        }
        _branches.add((target, directive));
      }
    }
  }

  void rootBranches() {
    for (final (String path, NamespaceDirective directive) in _branches) {
      final LibraryElement? library = _libraries[path];
      if (library != null) {
        _addVisible(library, directive);
      }
    }
  }

  void addExportDirective(ExportDirective directive) {
    final LibraryElement? library = directive.libraryExport?.exportedLibrary;
    if (library != null) {
      _addVisible(library, directive);
    }
  }

  void _addVisible(LibraryElement library, NamespaceDirective directive) {
    for (final MapEntry<String, Element> entry
        in library.exportNamespace.definedNames2.entries) {
      if (directive.exposes(entry.key.split('=').first)) {
        _addExport(entry.value);
      }
    }
  }

  void _addExport(Element element) {
    final DeadCodeId? key = deadCodeId(element);
    if (key == null || !_exported.add(key)) {
      return;
    }
    _roots.add(element);
    if (element is InterfaceElement) {
      for (final ExecutableElement member in <ExecutableElement>[
        ...element.interfaceMembers.values,
        ...element.methods.where((MethodElement method) => method.isStatic),
        ...element.getters.where((GetterElement getter) => getter.isStatic),
        ...element.setters.where((SetterElement setter) => setter.isStatic),
      ]) {
        if (member.isPublic) {
          _roots.add(member);
        }
      }
    }
  }
}
