import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/no-nosuchmethod`: no `noSuchMethod` override in an app's or a
/// package's `lib/`; implement the interface, or fake it in a test.
class NoNoSuchMethodRule extends StructureRule {
  @override
  String get id => 'smriti/no-nosuchmethod';

  @override
  String get guide => architectureLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/no-nosuchmethod',
    'noSuchMethod',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('noSuchMethod')) {
      return const <LintViolation>[];
    }
    final _Overrides v = _Overrides();
    unit!.accept(v);
    return <LintViolation>[
      for (final MethodDeclaration m in v.found)
        at(
          path,
          unit,
          m,
          '`noSuchMethod` override in lib/; implement the interface for '
          'real, or keep the fake in a test',
        ),
    ];
  }
}

class _Overrides extends RecursiveAstVisitor<void> {
  final List<MethodDeclaration> found = <MethodDeclaration>[];

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.name.lexeme == 'noSuchMethod') {
      found.add(node);
    }
    super.visitMethodDeclaration(node);
  }
}
