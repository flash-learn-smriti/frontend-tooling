import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _libSource = RegExp(r'^(apps|packages|tool)/[^/]+/lib/.+\.dart$');

/// `smriti/const-alias`: a public const whose initializer is only a private
/// const of the same file, which nothing else uses, is an alias; initialise
/// the public const with the value instead.
class ConstAliasRule extends LintRule {
  @override
  String get id => 'smriti/const-alias';

  @override
  String get guide => 'docs/guides/code_style.md#Naming';

  @override
  List<String> get covers => const <String>['smriti/const-alias'];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => _libSource.hasMatch(path);

  @override
  bool mayReport(String path, String source) => source.contains('= _');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!mayReport(path, source)) {
      return const <LintViolation>[];
    }
    final List<_Const> consts = _consts(unit!);
    if (consts.isEmpty) {
      return const <LintViolation>[];
    }
    final Map<(AstNode, String), VariableDeclaration> privates =
        <(AstNode, String), VariableDeclaration>{
          for (final _Const c in consts)
            if (c.name.startsWith('_')) (c.scope, c.name): c.declaration,
        };
    if (privates.isEmpty) {
      return const <LintViolation>[];
    }
    final _Uses uses = _Uses()..visitCompilationUnit(unit);
    final List<LintViolation> out = <LintViolation>[];
    for (final _Const c in consts) {
      if (c.name.startsWith('_')) {
        continue;
      }
      final Expression? init = c.declaration.initializer;
      if (init is! SimpleIdentifier) {
        continue;
      }
      final String target = init.name;
      if (!privates.containsKey((c.scope, target))) {
        continue;
      }
      if ((uses.counts[target] ?? 0) != 1) {
        continue;
      }
      out.add(
        violation(
          path,
          unit.lineInfo.getLocation(c.declaration.name.offset).lineNumber,
          '${c.name} only aliases $target; initialise ${c.name} with the '
          'value and delete $target',
        ),
      );
    }
    return out;
  }
}

class _Const {
  const _Const(this.scope, this.declaration);

  final AstNode scope;
  final VariableDeclaration declaration;

  String get name => declaration.name.lexeme;
}

List<_Const> _consts(CompilationUnit unit) {
  final _ConstCollector c = _ConstCollector(unit);
  unit.accept(c);
  return c.out;
}

class _ConstCollector extends RecursiveAstVisitor<void> {
  _ConstCollector(this.unit);

  final CompilationUnit unit;
  final List<_Const> out = <_Const>[];

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    if (node.variables.isConst) {
      out.addAll(<_Const>[
        for (final VariableDeclaration v in node.variables.variables)
          _Const(unit, v),
      ]);
    }
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (node.isStatic && node.fields.isConst) {
      final AstNode scope = node.thisOrAncestorOfType<CompilationUnitMember>()!;
      out.addAll(<_Const>[
        for (final VariableDeclaration v in node.fields.variables)
          _Const(scope, v),
      ]);
    }
  }
}

class _Uses extends RecursiveAstVisitor<void> {
  final Map<String, int> counts = <String, int>{};

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final AstNode? parent = node.parent;
    final bool declared =
        parent is VariableDeclaration && identical(parent.name, node);
    if (!declared && node.name.startsWith('_')) {
      counts[node.name] = (counts[node.name] ?? 0) + 1;
    }
  }
}
