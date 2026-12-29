import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _pages = RegExp(
  r'^(apps|packages)/[^/]+/lib/(.+/)?presentation/pages/.+\.dart$',
);

/// `smriti/page-structure`: a file under `presentation/pages/` declares
/// exactly one public widget, a `…Page`, whose build creates a scope or a
/// provider (`FeatureScope`, `BlocProvider`, `MultiBlocProvider`, …) before
/// its view.
class PageStructureRule extends StructureRule {
  @override
  String get id => 'smriti/page-structure';

  @override
  String get guide => 'docs/guides/state_management.md#Page structure';
  @override
  List<String> get covers => const <String>[
    'smriti/page-structure',
    'builds no scope or provider',
    'presentation/pages',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => _pages.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (isPartFile(unit!)) {
      return const <LintViolation>[];
    }
    final List<ClassDeclaration> classes = unit.declarations
        .whereType<ClassDeclaration>()
        .toList();
    final List<ClassDeclaration> public = <ClassDeclaration>[
      for (final ClassDeclaration c in classes)
        if (!_isPrivate(c)) c,
    ];
    final List<ClassDeclaration> pages = <ClassDeclaration>[
      for (final ClassDeclaration c in public)
        if (_nameOf(c).endsWith('Page')) c,
    ];
    final List<LintViolation> out = _shapeViolations(path, unit, public, pages);
    if (pages.isEmpty) {
      return <LintViolation>[
        ...out,
        violation(path, 1, 'a page file declares one public `…Page` widget'),
      ];
    }
    final ClassDeclaration page = pages.first;
    if (!_buildsProvider(page, classes)) {
      out.add(
        at(
          path,
          unit,
          page,
          '${_nameOf(page)} builds no scope or provider; a page builds '
          '`FeatureScope`/`BlocProvider` and hands a view the rest',
        ),
      );
    }
    return out;
  }

  List<LintViolation> _shapeViolations(
    String path,
    CompilationUnit unit,
    List<ClassDeclaration> public,
    List<ClassDeclaration> pages,
  ) => <LintViolation>[
    for (final ClassDeclaration c in public)
      if (!_nameOf(c).endsWith('Page'))
        at(
          path,
          unit,
          c,
          '${_nameOf(c)} is public in a page file; make it private or '
          'move it to presentation/widgets/',
        ),
    for (final ClassDeclaration c in pages.skip(1))
      at(path, unit, c, 'one `…Page` per file; move ${_nameOf(c)} out'),
  ];
}

String _nameOf(ClassDeclaration c) => c.namePart.typeName.lexeme;

bool _isPrivate(ClassDeclaration c) => _nameOf(c).startsWith('_');

bool _buildsProvider(ClassDeclaration page, List<ClassDeclaration> classes) {
  final String state = '_${_nameOf(page)}State';
  final _Providers v = _Providers();
  for (final ClassDeclaration c in classes) {
    if (c == page || _nameOf(c) == state) {
      c.accept(v);
    }
  }
  return v.found;
}

class _Providers extends RecursiveAstVisitor<void> {
  bool found = false;

  void _name(String n) {
    if (n.endsWith('Provider') || n.endsWith('Scope')) {
      found = true;
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _name(node.constructorName.type.name.lexeme);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final Expression? t = node.target;
    final String method = node.methodName.name;
    _name(_qualifier(t) ?? method);
    if (t != null && _isTypeName(method)) {
      _name(method);
    }
    super.visitMethodInvocation(node);
  }
}

String? _qualifier(Expression? target) => switch (target) {
  SimpleIdentifier() => target.name,
  PrefixedIdentifier() when _isTypeName(target.identifier.name) =>
    target.identifier.name,
  PropertyAccess() when _isTypeName(target.propertyName.name) =>
    target.propertyName.name,
  _ => null,
};

bool _isTypeName(String name) =>
    name.isNotEmpty && name.codeUnitAt(0) >= 0x41 && name.codeUnitAt(0) <= 0x5A;
