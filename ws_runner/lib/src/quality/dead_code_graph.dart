import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/dead_code_exports.dart';
import 'package:ws_runner/src/quality/dead_code_references.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

// quality-ignore: dependency-fan-out — DeadCodeGraph walks declaration nodes and element types, so its parameters are AST and analyzer types

const Set<String> _implicitlyInvoked = <String>{'call', 'toJson'};

typedef _ClassContext = ({
  ClassElement element,
  DeadCodeId owner,
  String path,
  DeadCodeReferences references,
  bool caller,
  bool module,
});

/// Declarations with their outgoing references; a candidate is a public
/// declaration not yet proven reachable from a root.
class DeadCodeGraph {
  final Map<DeadCodeId, DeadCodeReferences> _edges =
      <DeadCodeId, DeadCodeReferences>{};
  final Map<DeadCodeId, (String, int, String)> _candidates =
      <DeadCodeId, (String, int, String)>{};
  final Map<String, Set<DeadCodeId>> _instanceMembers =
      <String, Set<DeadCodeId>>{};
  final DeadCodeReferences _roots = DeadCodeReferences();
  late final DeadCodeExports _exports = DeadCodeExports(_roots);

  void addUnit(CompilationUnit unit, String path, {required bool caller}) {
    for (final Directive directive in unit.directives) {
      _addDirective(directive, path);
    }
    for (final CompilationUnitMember node in unit.declarations) {
      _addDeclaration(node, path, caller: caller);
    }
  }

  void addBranches(
    ResolvedUnitResult result,
    String path, {
    required HostFiles files,
  }) => _exports.addBranches(result, path, files: files);

  void _addDirective(Directive directive, String path) {
    if (directive is NamespaceDirective) {
      _validateNamespace(directive, path);
    }
    if (directive is ExportDirective) {
      _exports.addExportDirective(directive);
    }
    for (final Annotation annotation in directive.metadata) {
      annotation.accept(_roots);
    }
  }

  void _validateNamespace(NamespaceDirective directive, String path) {
    if (directive.uri.stringValue == 'dart:mirrors') {
      throw FormatException(
        '$deadCodeRule: $path uses dart:mirrors; reflective calls cannot be resolved',
      );
    }
  }

  void _addDeclaration(
    CompilationUnitMember node,
    String path, {
    required bool caller,
  }) {
    if (node is TopLevelVariableDeclaration) {
      _addTopLevelVariables(node, path, caller: caller);
      return;
    }
    final DeadCodeReferences references = _add(node, path, caller: caller);
    node.accept(references);
    if (node is ClassDeclaration) {
      _addClass(node, path, references, caller: caller);
    }
  }

  void _addTopLevelVariables(
    TopLevelVariableDeclaration node,
    String path, {
    required bool caller,
  }) {
    for (final VariableDeclaration variable in node.variables.variables) {
      final DeadCodeReferences references = _add(
        variable,
        path,
        caller: caller,
      );
      variable.accept(references);
      node.variables.type?.accept(references);
      for (final Annotation annotation in node.metadata) {
        annotation.accept(references);
      }
      if (isEntryPoint(node)) {
        _roots.add(variable.declaredFragment?.element);
      }
    }
  }

  DeadCodeReferences _add(
    Declaration node,
    String path, {
    required bool caller,
  }) {
    final Element? element = node.declaredFragment?.element;
    final DeadCodeId? key = deadCodeId(element);
    if (element == null || key == null) {
      node.accept(_roots);
      return _roots;
    }
    final DeadCodeReferences references = _edges.putIfAbsent(
      key,
      DeadCodeReferences.new,
    );
    if (_isRootDeclaration(node, element, caller)) {
      _roots.keys.add(key);
    }
    if (_isCandidateDeclaration(node, element, caller)) {
      final String name = node is MethodDeclaration
          ? '${element.enclosingElement!.displayName}.${element.name}'
          : element.name!;
      _candidates.putIfAbsent(key, () => (path, node.offset, name));
    }
    return references;
  }

  void _addClass(
    ClassDeclaration node,
    String path,
    DeadCodeReferences references, {
    required bool caller,
  }) {
    final ClassElement? element = node.declaredFragment?.element;
    final DeadCodeId? owner = deadCodeId(element);
    if (element == null || owner == null) {
      return;
    }
    final bool module = node.metadata.any(
      (Annotation a) => a.name.name.split('.').last == 'module',
    );
    for (final ClassMember member in node.body.members) {
      if (member is! MethodDeclaration) {
        if (isEntryPoint(member)) {
          _roots.keys.add(owner);
        }
        continue;
      }
      _addMethod(member, (
        element: element,
        owner: owner,
        path: path,
        references: references,
        caller: caller,
        module: module,
      ));
    }
    for (final InterfaceType type in element.interfaces) {
      for (final Name name in type.element.interfaceMembers.keys) {
        references
          ..add(element.getInterfaceMember(name))
          ..add(type.element.getInterfaceMember(name));
      }
    }
  }

  void _addMethod(MethodDeclaration member, _ClassContext context) {
    final ClassElement element = context.element;
    final DeadCodeId owner = context.owner;
    final String path = context.path;
    final DeadCodeReferences references = context.references;
    final bool caller = context.caller;
    final bool module = context.module;
    final ExecutableElement? method = member.declaredFragment?.element;
    final DeadCodeId? key = deadCodeId(method);
    if (method == null || key == null) {
      return;
    }
    final DeadCodeReferences body = _add(member, path, caller: caller)
      ..keys.add(owner);
    member.visitChildren(body);
    if (!method.isStatic) {
      _instanceMembers
          .putIfAbsent(method.displayName, () => <DeadCodeId>{})
          .add(key);
    }
    final Name? name = method.name == null
        ? null
        : Name(element.library.uri, method.name!);
    final List<ExecutableElement>? overrides = name == null || method.isStatic
        ? null
        : element.getOverridden(name);
    if (_isRetainedMethod(member, method, overrides, module)) {
      references.keys.add(key);
      overrides?.forEach(references.add);
    }
  }

  void report(QualityContext context) {
    _exports.rootBranches();
    final Set<DeadCodeId> reachable = reachableFrom(
      _roots,
      _edges,
      _instanceMembers,
    );
    for (final MapEntry<DeadCodeId, (String, int, String)> entry
        in _candidates.entries) {
      if (!reachable.contains(entry.key)) {
        final (String path, int offset, String name) = entry.value;
        context.report(deadCodeRule, path, offset, 'Unused declaration $name');
      }
    }
  }
}

Set<DeadCodeId> reachableFrom(
  DeadCodeReferences roots,
  Map<DeadCodeId, DeadCodeReferences> edges,
  Map<String, Set<DeadCodeId>> instanceMembers,
) {
  final Set<DeadCodeId> reachable = <DeadCodeId>{};
  final List<DeadCodeId> queue = <DeadCodeId>[];
  void enqueue(DeadCodeReferences refs) {
    for (final DeadCodeId key in <DeadCodeId>[
      ...refs.keys,
      for (final String name in refs.dynamicNames) ...?instanceMembers[name],
    ]) {
      if (edges.containsKey(key) && reachable.add(key)) {
        queue.add(key);
      }
    }
  }

  enqueue(roots);
  while (queue.isNotEmpty) {
    enqueue(edges[queue.removeLast()]!);
  }
  return reachable;
}

bool _isRootDeclaration(Declaration node, Element element, bool caller) =>
    caller ||
    isEntryPoint(node) ||
    (element is TopLevelFunctionElement && element.name == 'main');

bool _isCandidateDeclaration(Declaration node, Element element, bool caller) =>
    !caller &&
    element.isPublic &&
    (node is FunctionDeclaration ||
        node is ClassDeclaration ||
        (node is MethodDeclaration &&
            !node.isOperator &&
            element.enclosingElement!.isPublic));

bool _isRetainedMethod(
  MethodDeclaration member,
  ExecutableElement method,
  List<ExecutableElement>? overrides,
  bool module,
) =>
    module ||
    member.isOperator ||
    method.isAbstract ||
    overrides?.isNotEmpty == true ||
    (!method.isStatic && _implicitlyInvoked.contains(method.name));
