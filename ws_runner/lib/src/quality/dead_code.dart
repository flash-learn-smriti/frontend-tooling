import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/quality/context.dart';

void checkDeadCode(QualityContext context) {
  final List<_Declaration> declarations = <_Declaration>[];
  final Map<String, List<int>> byName = <String, List<int>>{};
  final Map<String, _Declaration> byKey = <String, _Declaration>{};
  final Set<String> roots = <String>{};
  final Set<String> exportedPaths = <String>{};
  for (final String path in context.sources.keys) {
    final CompilationUnit unit = context.unit(path);
    for (final Directive directive in unit.directives) {
      if (directive is ExportDirective) {
        final String? exported = context.resolve(
          path,
          directive.uri.stringValue ?? '',
        );
        if (exported != null) {
          exportedPaths.add(exported);
        }
      }
    }
    for (final CompilationUnitMember member in unit.declarations) {
      if (member is FunctionDeclaration) {
        final _Declaration declaration = _Declaration(
          member.name.lexeme,
          path,
          member.offset,
          member,
        );
        _add(declarations, byName, byKey, declaration);
        if (member.name.lexeme == 'register' ||
            member.name.lexeme == 'callback' ||
            member.name.lexeme == 'main' ||
            member.metadata.any(_entryPoint)) {
          roots.add(declaration.key);
        }
      } else if (member is ClassDeclaration) {
        final String name = member.namePart.typeName.lexeme;
        final _Declaration declaration = _Declaration(
          name,
          path,
          member.offset,
          member,
        );
        _add(declarations, byName, byKey, declaration);
        if (member.metadata.any(_entryPoint) || _frameworkClass(member)) {
          roots.add(declaration.key);
        }
        for (final ClassMember child in member.body.members) {
          if (child is MethodDeclaration && child.name.lexeme.isNotEmpty) {
            final _Declaration method = _Declaration(
              '$name.${child.name.lexeme}',
              path,
              child.offset,
              child,
            );
            _add(declarations, byName, byKey, method);
            if (child.metadata.any(_entryPoint) ||
                child.metadata.any(
                  (Annotation a) => a.name.name == 'override',
                )) {
              roots
                ..add(method.key)
                ..add(declaration.key);
            }
          }
        }
      }
    }
  }
  for (final _Declaration d in declarations) {
    if (exportedPaths.contains(d.path) && !d.name.startsWith('_')) {
      roots.add(d.key);
    }
  }
  final Set<String> reachable = <String>{...roots};
  final List<String> queue = <String>[...roots];
  while (queue.isNotEmpty) {
    final String key = queue.removeLast();
    final _Declaration? declaration = byKey[key];
    if (declaration == null) {
      continue;
    }
    final _ReferenceVisitor visitor = _ReferenceVisitor();
    declaration.node.accept(visitor);
    for (final String name in visitor.names) {
      for (final int index in byName[name] ?? const <int>[]) {
        final String next = declarations[index].key;
        if (reachable.add(next)) {
          queue.add(next);
        }
      }
    }
  }
  final Set<String> activePackages = <String>{
    ...roots.map((String key) => _package(key.substring(0, key.indexOf('|')))),
  };
  for (final _Declaration d in declarations) {
    if (!activePackages.contains(_package(d.path)) ||
        reachable.contains(d.key)) {
      continue;
    }
    if (context.targets.contains(d.path)) {
      context.report(
        'dead-code',
        d.path,
        d.offset,
        'Unused declaration ${d.name}',
      );
    }
  }
}

void _add(
  List<_Declaration> declarations,
  Map<String, List<int>> byName,
  Map<String, _Declaration> byKey,
  _Declaration d,
) {
  final int index = declarations.length;
  declarations.add(d);
  byKey[d.key] = d;
  byName.putIfAbsent(d.name.split('.').last, () => <int>[]).add(index);
}

bool _entryPoint(Annotation annotation) =>
    annotation.name.name == 'pragma' &&
    annotation.arguments?.arguments.any(
          (Argument argument) => argument.toSource().contains('entry-point'),
        ) ==
        true;
bool _frameworkClass(ClassDeclaration node) {
  final String? superclass = node.extendsClause?.superclass.name.lexeme;
  return superclass?.endsWith('Widget') == true ||
      superclass?.endsWith('Binding') == true;
}

String _package(String path) {
  if (path.startsWith('lib/')) {
    return 'lib';
  }
  final int lib = path.indexOf('/lib/');
  return lib < 0 ? path : path.substring(0, lib);
}

class _Declaration {
  const _Declaration(this.name, this.path, this.offset, this.node);
  final String name;
  final String path;
  final int offset;
  final AstNode node;
  String get key => '$path|$name';
}

class _ReferenceVisitor extends RecursiveAstVisitor<void> {
  final Set<String> names = <String>{};
  @override
  void visitNamedType(NamedType node) {
    names.add(node.name.lexeme);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    names.add(node.name);
    super.visitSimpleIdentifier(node);
  }
}
