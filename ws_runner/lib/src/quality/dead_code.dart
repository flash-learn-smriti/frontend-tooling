import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/analyzer_cache.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

const String _rule = 'dead-code';

const Set<String> _implicitlyInvoked = <String>{'call', 'toJson'};

typedef _Id = (String, int, ElementKind);
typedef _ClassContext = ({
  ClassElement element,
  _Id owner,
  String path,
  _References references,
  bool caller,
  bool module,
});

Future<void> checkDeadCode(
  QualityContext context, {
  required String root,
  required Map<String, bool> inputs,
  HostFiles files = const IoHostFiles(),
}) async {
  if (context.targets.isEmpty) {
    return;
  }
  final Map<String, String> absolutePaths = <String, String>{
    for (final String path in inputs.keys)
      path: analyzerPath(p.join(root, path)),
  };
  final AnalysisContextCollection collection = AnalysisContextCollection(
    includedPaths: absolutePaths.values.toList(),
    sdkPath: dartSdkPath(files: files),
  );
  final _Graph graph = _Graph();
  try {
    for (final MapEntry<String, String> entry in absolutePaths.entries) {
      final String path = entry.key;
      final ResolvedUnitResult result = await _resolvedUnit(
        collection,
        entry.value,
        path,
      );
      _rejectErrors(result, path);
      graph
        ..addUnit(result.unit, path, caller: inputs[path]!)
        ..addBranches(result, path, files: files);
    }
    graph.report(context);
  } finally {
    await collection.dispose();
  }
}

Future<ResolvedUnitResult> _resolvedUnit(
  AnalysisContextCollection collection,
  String absolute,
  String path,
) async {
  final SomeResolvedUnitResult result = await collection
      .contextFor(absolute)
      .currentSession
      .getResolvedUnit(absolute);
  if (result is! ResolvedUnitResult || !result.exists) {
    throw FormatException('$_rule: could not resolve $path');
  }
  return result;
}

void _rejectErrors(ResolvedUnitResult result, String path) {
  for (final Diagnostic diagnostic in result.diagnostics) {
    if (diagnostic.severity == Severity.error) {
      final int line = result.lineInfo
          .getLocation(diagnostic.offset)
          .lineNumber;
      throw FormatException('$_rule: $path:$line: ${diagnostic.message}');
    }
  }
}

class _Graph {
  final Map<_Id, _References> _edges = <_Id, _References>{};
  final Map<_Id, (String, int, String)> _candidates =
      <_Id, (String, int, String)>{};
  final Map<String, Set<_Id>> _instanceMembers = <String, Set<_Id>>{};
  final _References _roots = _References();
  final Set<_Id> _exported = <_Id>{};
  final Map<String, LibraryElement> _libraries = <String, LibraryElement>{};
  final List<(String, NamespaceDirective)> _branches =
      <(String, NamespaceDirective)>[];

  void addUnit(CompilationUnit unit, String path, {required bool caller}) {
    for (final Directive directive in unit.directives) {
      _addDirective(directive, path);
    }
    for (final CompilationUnitMember node in unit.declarations) {
      _addDeclaration(node, path, caller: caller);
    }
  }

  void _addDirective(Directive directive, String path) {
    if (directive is NamespaceDirective) {
      _validateNamespace(directive, path);
    }
    if (directive is ExportDirective) {
      _addExportDirective(directive);
    }
    for (final Annotation annotation in directive.metadata) {
      annotation.accept(_roots);
    }
  }

  void _validateNamespace(NamespaceDirective directive, String path) {
    if (directive.uri.stringValue == 'dart:mirrors') {
      throw FormatException(
        '$_rule: $path uses dart:mirrors; reflective calls cannot be resolved',
      );
    }
  }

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
            '$_rule: $path has a conditional branch that cannot be resolved: ${literal.stringValue}',
          );
        }
        _branches.add((target, directive));
      }
    }
  }

  void _rootBranches() {
    for (final (String path, NamespaceDirective directive) in _branches) {
      final LibraryElement? library = _libraries[path];
      if (library != null) {
        _addVisible(library, directive);
      }
    }
  }

  void _addExportDirective(ExportDirective directive) {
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

  void _addDeclaration(
    CompilationUnitMember node,
    String path, {
    required bool caller,
  }) {
    if (node is TopLevelVariableDeclaration) {
      _addTopLevelVariables(node, path, caller: caller);
      return;
    }
    final _References references = _add(node, path, caller: caller);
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
      final _References references = _add(variable, path, caller: caller);
      variable.accept(references);
      node.variables.type?.accept(references);
      for (final Annotation annotation in node.metadata) {
        annotation.accept(references);
      }
      if (_entryPoint(node)) {
        _roots.add(variable.declaredFragment?.element);
      }
    }
  }

  void _addExport(Element element) {
    final _Id? key = _id(element);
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

  _References _add(Declaration node, String path, {required bool caller}) {
    final Element? element = node.declaredFragment?.element;
    final _Id? key = _id(element);
    if (element == null || key == null) {
      node.accept(_roots);
      return _roots;
    }
    final _References references = _edges.putIfAbsent(key, _References.new);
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

  bool _isRootDeclaration(Declaration node, Element element, bool caller) =>
      caller ||
      _entryPoint(node) ||
      (element is TopLevelFunctionElement && element.name == 'main');

  bool _isCandidateDeclaration(
    Declaration node,
    Element element,
    bool caller,
  ) =>
      !caller &&
      element.isPublic &&
      (node is FunctionDeclaration ||
          node is ClassDeclaration ||
          (node is MethodDeclaration &&
              !node.isOperator &&
              element.enclosingElement!.isPublic));

  void _addClass(
    ClassDeclaration node,
    String path,
    _References references, {
    required bool caller,
  }) {
    final ClassElement? element = node.declaredFragment?.element;
    final _Id? owner = _id(element);
    if (element == null || owner == null) {
      return;
    }
    final bool module = node.metadata.any(
      (Annotation a) => a.name.name.split('.').last == 'module',
    );
    for (final ClassMember member in node.body.members) {
      if (member is! MethodDeclaration) {
        if (_entryPoint(member)) {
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
    final _Id owner = context.owner;
    final String path = context.path;
    final _References references = context.references;
    final bool caller = context.caller;
    final bool module = context.module;
    final ExecutableElement? method = member.declaredFragment?.element;
    final _Id? key = _id(method);
    if (method == null || key == null) {
      return;
    }
    final _References body = _add(member, path, caller: caller)
      ..keys.add(owner);
    member.visitChildren(body);
    if (!method.isStatic) {
      _instanceMembers.putIfAbsent(method.displayName, () => <_Id>{}).add(key);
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

  void report(QualityContext context) {
    _rootBranches();
    final Set<_Id> reachable = <_Id>{};
    final List<_Id> queue = <_Id>[];
    void enqueue(_References refs) {
      for (final _Id key in <_Id>[
        ...refs.keys,
        for (final String name in refs.dynamicNames) ...?_instanceMembers[name],
      ]) {
        if (_edges.containsKey(key) && reachable.add(key)) {
          queue.add(key);
        }
      }
    }

    enqueue(_roots);
    while (queue.isNotEmpty) {
      enqueue(_edges[queue.removeLast()]!);
    }
    for (final MapEntry<_Id, (String, int, String)> entry
        in _candidates.entries) {
      if (!reachable.contains(entry.key)) {
        final (String path, int offset, String name) = entry.value;
        context.report(_rule, path, offset, 'Unused declaration $name');
      }
    }
  }
}

_Id? _id(Element? element) {
  final Element? declaration = switch (element?.baseElement) {
    final PropertyAccessorElement accessor when accessor.isOriginVariable =>
      accessor.variable,
    final ConstructorElement constructor => constructor.enclosingElement,
    final FieldElement field => field.enclosingElement,
    final Element other => other,
    null => null,
  };
  final Fragment? fragment = declaration?.firstFragment;
  final String? path = fragment?.libraryFragment?.source.fullName;
  return path == null ? null : (path, fragment!.offset, declaration!.kind);
}

bool _entryPoint(AnnotatedNode node) =>
    node.metadata.any(
      (Annotation a) => switch (a.name.name.split('.').last) {
        'InjectableInit' ||
        'singleton' ||
        'Singleton' ||
        'lazySingleton' ||
        'LazySingleton' ||
        'injectable' ||
        'Injectable' ||
        'module' => true,
        'pragma' =>
          a.elementAnnotation
                  ?.computeConstantValue()
                  ?.getField('name')
                  ?.toStringValue()
                  ?.endsWith(':entry-point') ??
              false,
        _ => false,
      },
    ) ||
    node.metadata.any(
      (Annotation a) => a.name.name.endsWith('InjectableInit.microPackage'),
    );

class _References extends GeneralizingAstVisitor<void> {
  final Set<_Id> keys = <_Id>{};
  final Set<String> dynamicNames = <String>{};

  void add(Element? element) {
    final _Id? key = _id(element);
    if (key != null) {
      keys.add(key);
      if (element?.enclosingElement is InstanceElement) {
        final _Id? owner = _id(element!.enclosingElement);
        if (owner != null) {
          keys.add(owner);
        }
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.thisOrAncestorOfType<ClassDeclaration>() == null) {
      super.visitMethodDeclaration(node);
    }
  }

  @override
  void visitNode(AstNode node) {
    add(_referencedElement(node));
    if (node is CompoundAssignmentExpression) {
      add(node.readElement);
      add(node.writeElement);
    }
    _addDynamicName(node);
    super.visitNode(node);
  }

  void _addDynamicName(AstNode node) {
    final String? name = _dynamicMemberName(node);
    if (name != null) {
      dynamicNames.add(name);
    }
  }
}

Element? _referencedElement(AstNode node) => switch (node) {
  SimpleIdentifier() => node.element,
  NamedType() => node.element,
  ConstructorReferenceNode() => node.element,
  Annotation() => node.element,
  PatternField() => node.element,
  MethodReferenceExpression() => node.element,
  FunctionExpressionInvocation() => node.element,
  _ => null,
};

String? _dynamicMemberName(AstNode node) => switch (node) {
  MethodInvocation(
    :final SimpleIdentifier methodName,
    :final Expression? realTarget,
  )
      when methodName.element == null &&
          realTarget?.staticType is DynamicType =>
    methodName.name,
  PropertyAccess(
    :final SimpleIdentifier propertyName,
    :final Expression realTarget,
  )
      when propertyName.element == null &&
          realTarget.staticType is DynamicType =>
    propertyName.name,
  PrefixedIdentifier(
    :final SimpleIdentifier identifier,
    :final SimpleIdentifier prefix,
  )
      when identifier.element == null && prefix.staticType is DynamicType =>
    identifier.name,
  _ => null,
};
