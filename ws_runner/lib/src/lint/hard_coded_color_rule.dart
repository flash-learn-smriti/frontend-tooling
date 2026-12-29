import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/hard-coded-color`: UI code builds no `Color(<int literal>)`,
/// `Color.fromARGB`/`Color.fromRGBO` and reads no `Colors.<name>` but
/// `Colors.transparent`; colours come from the `ColorScheme`.
class HardCodedColorRule extends UiLintRule {
  const HardCodedColorRule()
    : super(
        id: 'smriti/hard-coded-color',
        covers: const <String>[
          'smriti/hard-coded-color',
          'Color(0x',
          'Color.fromARGB',
          'Color.fromRGBO',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('Color')) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    unit!.accept(
      CallVisitor((AstNode node, String? callee, ArgumentList args) {
        final List<Expression> positional = positionalOf(args);
        final bool literalColor =
            callee == 'Color' &&
            positional.isNotEmpty &&
            isNumber(positional.first);
        final bool rgbConstructor =
            callee == 'Color.fromARGB' || callee == 'Color.fromRGBO';
        if (literalColor || rgbConstructor) {
          out.add(
            at(
              path,
              unit,
              node,
              'hard-coded `$callee`; use a `ColorScheme` role',
            ),
          );
        }
      }),
    );
    final _MaterialColors colors = _MaterialColors();
    unit.accept(colors);
    for (final (AstNode node, String name) in colors.found) {
      out.add(
        at(
          path,
          unit,
          node,
          'hard-coded `Colors.$name`; use a `ColorScheme` role '
          '(only `Colors.transparent` is allowed)',
        ),
      );
    }
    return out;
  }
}

class _MaterialColors extends RecursiveAstVisitor<void> {
  final List<(AstNode, String)> found = <(AstNode, String)>[];

  void _check(AstNode node, String owner, String name) {
    if (owner == 'Colors' && name != 'transparent') {
      found.add((node, name));
    }
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _check(node, node.prefix.name, node.identifier.name);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    final Expression? target = node.target;
    if (target is PrefixedIdentifier && target.identifier.name == 'Colors') {
      _check(node, 'Colors', node.propertyName.name);
    }
    super.visitPropertyAccess(node);
  }
}
