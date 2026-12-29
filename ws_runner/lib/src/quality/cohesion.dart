import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/helper_extensions.dart';

void checkCohesion(QualityContext context) {
  for (final MapEntry<String, List<String>> library
      in context.libraries.entries) {
    final List<String> paths = library.value;
    final Map<String, List<MapEntry<String, ExtensionDeclaration>>>
    extensionsByType = indexHelperExtensions(context, paths);
    for (final String declarationPath in paths) {
      for (final ClassDeclaration declaration
          in context
              .unit(declarationPath)
              .declarations
              .whereType<ClassDeclaration>()) {
        _checkClass(context, declaration, declarationPath, extensionsByType);
      }
    }
  }
}

void _checkClass(
  QualityContext context,
  ClassDeclaration declaration,
  String declarationPath,
  Map<String, List<MapEntry<String, ExtensionDeclaration>>> extensionsByType,
) {
  final String name = declaration.namePart.typeName.lexeme;
  final String? superclass = declaration.extendsClause?.superclass.name.lexeme;
  if (_isExcludedClass(declaration, name, superclass)) {
    return;
  }
  final _ClassMembers members = _ClassMembers();
  _addMembers(members, declaration.body.members, declarationPath);
  for (final MapEntry<String, ExtensionDeclaration> extension
      in extensionsByType[name] ??
          const <MapEntry<String, ExtensionDeclaration>>[]) {
    _addMembers(members, extension.value.body.members, extension.key);
  }
  if (members.fields.isEmpty || members.methods.length < 5) {
    return;
  }
  final int groups = _countComponents(
    _connectionGraph(members.methods, members.fields),
  );
  if (groups < 2) {
    return;
  }
  final _ReportSite? site = _reportSite(
    context,
    declaration,
    declarationPath,
    members.methods,
  );
  if (site != null) {
    context.report(
      'cohesion',
      site.path,
      site.offset,
      'Class $name has $groups disconnected method groups (limit: 1)',
    );
  }
}

void _addMembers(
  _ClassMembers target,
  Iterable<ClassMember> members,
  String path,
) {
  for (final ClassMember member in members) {
    if (member is FieldDeclaration && member.isStatic != true) {
      target.fields.addAll(
        member.fields.variables.map(
          (VariableDeclaration variable) => variable.name.lexeme,
        ),
      );
    } else if (member is MethodDeclaration &&
        member.isStatic != true &&
        member.body is! EmptyFunctionBody) {
      target.methods.add(_Method(member.name.lexeme, member.body, path));
    }
  }
}

List<Set<int>> _connectionGraph(List<_Method> methods, Set<String> fields) {
  final List<Set<String>> identifiers = methods
      .map((_Method method) => _identifiers(method.body))
      .toList();
  final List<Set<int>> graph = List<Set<int>>.generate(
    methods.length,
    (_) => <int>{},
  );
  for (int i = 0; i < methods.length; i++) {
    for (int j = i + 1; j < methods.length; j++) {
      if (identifiers[i].intersection(identifiers[j]).any(fields.contains) ||
          identifiers[i].contains(methods[j].name) ||
          identifiers[j].contains(methods[i].name)) {
        graph[i].add(j);
        graph[j].add(i);
      }
    }
  }
  return graph;
}

int _countComponents(List<Set<int>> graph) {
  int groups = 0;
  final Set<int> seen = <int>{};
  for (int i = 0; i < graph.length; i++) {
    if (seen.add(i)) {
      groups++;
      _visitComponent(i, graph, seen);
    }
  }
  return groups;
}

void _visitComponent(int start, List<Set<int>> graph, Set<int> seen) {
  final List<int> pending = <int>[start];
  while (pending.isNotEmpty) {
    pending.addAll(graph[pending.removeLast()].where(seen.add));
  }
}

_ReportSite? _reportSite(
  QualityContext context,
  ClassDeclaration declaration,
  String declarationPath,
  List<_Method> methods,
) {
  if (context.targets.contains(declarationPath)) {
    return _ReportSite(declarationPath, declaration.offset);
  }
  final _Method? contributor = methods.cast<_Method?>().firstWhere(
    (_Method? method) =>
        method != null && context.targets.contains(method.path),
    orElse: () => null,
  );
  if (contributor == null) {
    return null;
  }
  return _ReportSite(contributor.path, contributor.body.offset);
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

class _ClassMembers {
  final List<_Method> methods = <_Method>[];
  final Set<String> fields = <String>{};
}

class _ReportSite {
  const _ReportSite(this.path, this.offset);
  final String path;
  final int offset;
}

class _Method {
  const _Method(this.name, this.body, this.path);
  final String name;
  final AstNode body;
  final String path;
}
