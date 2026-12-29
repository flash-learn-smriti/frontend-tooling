import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const Set<String> _texts = <String>{'Text', 'SelectableText'};
const Set<String> _labels = <String>{
  'hintText',
  'labelText',
  'helperText',
  'errorText',
  'tooltip',
  'semanticLabel',
};

/// `smriti/literal-ui-string`: UI code passes no non-empty string literal,
/// interpolated or not, as the text of `Text(`/`SelectableText(` or as
/// `hintText:`, `labelText:`, `helperText:`, `errorText:`, `tooltip:` or
/// `semanticLabel:`; user-visible text comes from `context.l10n`.
class LiteralUiStringRule extends UiLintRule {
  const LiteralUiStringRule()
    : super(
        id: 'smriti/literal-ui-string',
        guide: 'docs/guides/localization.md#Lint rules',
        covers: const <String>[
          'smriti/literal-ui-string',
          'hintText:',
          'labelText:',
          'semanticLabel:',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final List<LintViolation> out = <LintViolation>[];
    void flag(Expression value, String where) {
      if (_isLiteral(value)) {
        out.add(
          at(
            path,
            unit!,
            value,
            'string literal as $where; add an ARB key and read it from '
            '`context.l10n`',
          ),
        );
      }
    }

    unit!.accept(
      CallVisitor((AstNode node, String? callee, ArgumentList args) {
        if (_texts.contains(callee)) {
          final List<Expression> positional = positionalOf(args);
          if (positional.isNotEmpty) {
            flag(positional.first, 'the text of `$callee(`');
          }
        }
        for (final MapEntry<String, Expression> e in namedOf(args).entries) {
          if (_labels.contains(e.key)) {
            flag(e.value, '`${e.key}:`');
          }
        }
      }),
    );
    return out;
  }
}

bool _isLiteral(Expression e) => switch (e) {
  SimpleStringLiteral(:final String value) => value.isNotEmpty,
  StringInterpolation() || AdjacentStrings() => true,
  _ => false,
};
