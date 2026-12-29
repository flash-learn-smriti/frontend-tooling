import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

final RegExp _concrete = RegExp(r'^_?[A-Z]\w*(Bloc|Cubit)$');

final RegExp _boundary = RegExp('(^|/)test/boundary/');

const Set<String> _plainTests = <String>{'test', 'blocTest'};

/// `smriti/widget-test-real-bloc`: a file with `testWidgets` constructs no
/// concrete bloc or cubit outside `test` and `blocTest` bodies; it uses a
/// mocktail mock or `MockBloc`. Exempt: files under a member's `test/boundary/`
/// directory, which exercise real blocs on purpose.
class WidgetTestRealBlocRule extends TestLintRule {
  const WidgetTestRealBlocRule()
    : super(
        id: 'smriti/widget-test-real-bloc',
        covers: const <String>[
          'smriti/widget-test-real-bloc',
          'real bloc',
          'real cubit',
        ],
      );

  @override
  bool appliesTo(String path) =>
      isTestSource(path) && !_boundary.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('testWidgets') ||
        (!source.contains('Bloc') && !source.contains('Cubit'))) {
      return const <LintViolation>[];
    }
    final _Constructions v = _Constructions();
    unit!.accept(v);
    return <LintViolation>[
      for (final (AstNode n, String name) in v.found)
        at(
          path,
          unit,
          n,
          'constructs a real $name in a widget-test file; a real bloc froze '
          'the test run. Use a `Mock$name extends MockBloc`/`MockCubit` and '
          'stub its state',
        ),
    ];
  }
}

class _Constructions extends RecursiveAstVisitor<void> {
  final List<(AstNode, String)> found = <(AstNode, String)>[];

  void _check(AstNode node, String name) {
    final String bare = name.startsWith('_') ? name.substring(1) : name;
    if (_concrete.hasMatch(name) && !bare.startsWith('Mock')) {
      found.add((node, bare));
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _check(node, node.constructorName.type.name.lexeme);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final Expression? target = node.target;
    if (target == null && _plainTests.contains(node.methodName.name)) {
      return;
    }
    if (target == null) {
      _check(node, node.methodName.name);
    } else if (target is SimpleIdentifier &&
        _concrete.hasMatch(target.name) &&
        node.methodName.name.isNotEmpty) {
      _check(node, target.name);
    }
    super.visitMethodInvocation(node);
  }
}
