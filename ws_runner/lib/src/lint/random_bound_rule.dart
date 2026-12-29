import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

// quality-ignore: dependency-fan-out — visitor dependencies are the AST node types overridden

const Set<String> _draws = <String>{'nextInt', 'nextDouble', 'nextBool'};

/// `smriti/random-bound`: no random draw inside a loop condition (it is
/// redrawn each iteration), and no unseeded `Random()` in a test.
class RandomBoundRule extends TestLintRule {
  const RandomBoundRule()
    : super(
        id: 'smriti/random-bound',
        covers: const <String>[
          'smriti/random-bound',
          'Random()',
          'Random.secure',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('Random') && !source.contains('next')) {
      return const <LintViolation>[];
    }
    final _Random v = _Random();
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.inCondition)
        at(
          path,
          unit,
          n,
          'random draw in a loop condition is redrawn every iteration; draw '
          'the bound once into a local before the loop',
        ),
      for (final AstNode n in v.unseeded)
        at(
          path,
          unit,
          n,
          'unseeded Random makes the test non-deterministic; pass a seed: '
          '`Random(42)`',
        ),
    ];
  }
}

class _Random extends RecursiveAstVisitor<void> {
  final List<AstNode> inCondition = <AstNode>[];
  final List<AstNode> unseeded = <AstNode>[];
  int _conditionDepth = 0;

  void _inCondition(Expression? condition) {
    if (condition == null) {
      return;
    }
    _conditionDepth++;
    condition.accept(this);
    _conditionDepth--;
  }

  @override
  void visitForPartsWithDeclarations(ForPartsWithDeclarations node) {
    node.variables.accept(this);
    _inCondition(node.condition);
    node.updaters.accept(this);
  }

  @override
  void visitForPartsWithExpression(ForPartsWithExpression node) {
    node.initialization?.accept(this);
    _inCondition(node.condition);
    node.updaters.accept(this);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    _inCondition(node.condition);
    node.body.accept(this);
  }

  @override
  void visitDoStatement(DoStatement node) {
    node.body.accept(this);
    _inCondition(node.condition);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    final Expression? target = node.target;
    if (_conditionDepth > 0 && node.target != null && _draws.contains(name)) {
      inCondition.add(node);
    }
    if (target == null &&
        name == 'Random' &&
        node.argumentList.arguments.isEmpty) {
      unseeded.add(node);
    }
    if (target is SimpleIdentifier &&
        target.name == 'Random' &&
        name == 'secure') {
      unseeded.add(node);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'Random' &&
        (node.constructorName.name?.name == 'secure' ||
            (node.constructorName.name == null &&
                node.argumentList.arguments.isEmpty))) {
      unseeded.add(node);
    }
    super.visitInstanceCreationExpression(node);
  }
}
