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
        if (!c.namePart.typeName.lexeme.startsWith('_')) c,
    ];
    final List<ClassDeclaration> pages = <ClassDeclaration>[
      for (final ClassDeclaration c in public)
        if (c.namePart.typeName.lexeme.endsWith('Page')) c,
    ];
    final List<LintViolation> out = <LintViolation>[
      for (final ClassDeclaration c in public)
        if (!c.namePart.typeName.lexeme.endsWith('Page'))
          at(
            path,
            unit,
            c,
            '${c.namePart.typeName.lexeme} is public in a page file; make it private or '
            'move it to presentation/widgets/',
          ),
      for (final ClassDeclaration c in pages.skip(1))
        at(
          path,
          unit,
          c,
          'one `…Page` per file; move ${c.namePart.typeName.lexeme} out',
        ),
    ];
    if (pages.isEmpty) {
      return <LintViolation>[
        ...out,
        violation(path, 1, 'a page file declares one public `…Page` widget'),
      ];
    }
    final ClassDeclaration page = pages.first;
    final String state = '_${page.namePart.typeName.lexeme}State';
    final _Providers v = _Providers();
    for (final ClassDeclaration c in classes) {
      if (c == page || c.namePart.typeName.lexeme == state) {
        c.accept(v);
      }
    }
    if (!v.found) {
      out.add(
        at(
          path,
          unit,
          page,
          '${page.namePart.typeName.lexeme} builds no scope or provider; a page builds '
          '`FeatureScope`/`BlocProvider` and hands a view the rest',
        ),
      );
    }
    return out;
  }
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
    _name(t is SimpleIdentifier ? t.name : node.methodName.name);
    super.visitMethodInvocation(node);
  }
}
