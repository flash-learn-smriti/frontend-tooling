import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

/// The types `find.byType` may not name, each with the finder to use.
const Map<String, String> finderDenylist = <String, String>{
  'Skeletonizer':
      'find a widget inside the skeleton and assert its enabled ancestor '
      'Skeletonizer, or the `findSkeletonizer` helper once test_support has it',
};

/// `smriti/finder-denylist`: no `find.byType(T)` for a type on
/// [finderDenylist].
class FinderDenylistRule extends TestLintRule {
  FinderDenylistRule([this.denylist = finderDenylist]);

  final Map<String, String> denylist;

  @override
  String get id => 'smriti/finder-denylist';
  @override
  List<String> get covers => const <String>[
    'smriti/finder-denylist',
    'find.byType(Skeletonizer)',
    'findSkeletonizer',
  ];

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('byType') || !denylist.keys.any(source.contains)) {
      return const <LintViolation>[];
    }
    final _ByType v = _ByType(denylist);
    unit!.accept(v);
    return <LintViolation>[
      for (final (AstNode n, String type) in v.found)
        at(path, unit, n, 'find.byType($type); ${denylist[type]}'),
    ];
  }
}

class _ByType extends RecursiveAstVisitor<void> {
  _ByType(this.denylist);

  final Map<String, String> denylist;
  final List<(AstNode, String)> found = <(AstNode, String)>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final Expression? target = node.target;
    final NodeList<Argument> args = node.argumentList.arguments;
    if (node.methodName.name == 'byType' &&
        target is SimpleIdentifier &&
        target.name == 'find' &&
        args.isNotEmpty) {
      final Argument first = args.first;
      final String? type = switch (first) {
        SimpleIdentifier(:final String name) => name,
        TypeLiteral(:final NamedType type) => type.name.lexeme,
        _ => null,
      };
      if (type != null && denylist.containsKey(type)) {
        found.add((node, type));
      }
    }
    super.visitMethodInvocation(node);
  }
}
