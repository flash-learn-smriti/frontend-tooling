import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/hard-coded-type`: UI code calls no `TextStyle(…)` with arguments and
/// passes no literal `fontSize:` or `FontWeight.<name>` `fontWeight:`; text
/// comes from the `TextTheme`, adjusted with `copyWith`.
class HardCodedTypeRule extends UiLintRule {
  const HardCodedTypeRule()
    : super(
        id: 'smriti/hard-coded-type',
        covers: const <String>[
          'smriti/hard-coded-type',
          'TextStyle(',
          'fontSize:',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('TextStyle') &&
        !source.contains('fontSize') &&
        !source.contains('fontWeight')) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    unit!.accept(
      CallVisitor((AstNode node, String? callee, ArgumentList args) {
        if (callee == 'TextStyle' && args.arguments.isNotEmpty) {
          out.add(
            at(
              path,
              unit,
              node,
              'bare `TextStyle(`; start from a `TextTheme` style and `copyWith`',
            ),
          );
        }
        final Map<String, Expression> named = namedOf(args);
        final Expression? size = named['fontSize'];
        if (size != null && isNumber(size)) {
          out.add(
            at(
              path,
              unit,
              size,
              'literal `fontSize:`; pick the `TextTheme` style of that size',
            ),
          );
        }
        final Expression? weight = named['fontWeight'];
        if (weight is PrefixedIdentifier &&
            weight.prefix.name == 'FontWeight') {
          out.add(
            at(
              path,
              unit,
              weight,
              'literal `fontWeight:`; use a `UiConfig` weight or the '
              '`TextTheme` style that carries it',
            ),
          );
        }
      }),
    );
    return out;
  }
}
