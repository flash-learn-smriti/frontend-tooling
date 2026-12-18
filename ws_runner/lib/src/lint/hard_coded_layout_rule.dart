import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const Set<String> _radii = <String>{'BorderRadius.circular', 'Radius.circular'};
const Set<String> _anyCallNames = <String>{'strokeWidth', 'elevation'};
const Set<String> _boxNames = <String>{'width', 'height'};
const Set<String> _motionUnits = <String>{
  'seconds',
  'milliseconds',
  'microseconds',
};

/// `smriti/hard-coded-layout`: UI code passes no non-zero numeric literal to
/// `EdgeInsets.*`, `EdgeInsetsDirectional.*`, `BorderRadius.circular`,
/// `Radius.circular`, `SizedBox(width:/height:)`, `strokeWidth:`,
/// `elevation:` or `Duration(seconds:/milliseconds:/microseconds:)`; sizes
/// and motion come from `UiConfig`, or from a purpose-named top-level
/// `const`, whose initializer is exempt. Calendar spans (`days:`, `hours:`,
/// `minutes:`) are date maths, not motion.
class HardCodedLayoutRule extends UiLintRule {
  @override
  String get id => 'smriti/hard-coded-layout';

  @override
  List<String> get covers => const <String>[
    'smriti/hard-coded-layout',
    'EdgeInsets.all(',
    'BorderRadius.circular',
  ];

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final List<LintViolation> out = <LintViolation>[];
    void flag(Expression value, String where) {
      if (isNonZeroNumber(value)) {
        out.add(
          at(
            path,
            unit!,
            value,
            'literal ${bareExpression(value).toSource()} in $where; use a '
            '`UiConfig` constant or a purpose-named top-level const '
            '(placement: design_system#Non-negotiables)',
          ),
        );
      }
    }

    unit!.accept(
      CallVisitor((AstNode node, String? callee, ArgumentList args) {
        if (inTopLevelConst(node)) {
          return;
        }
        final Map<String, Expression> named = namedOf(args);
        if (callee != null &&
            (callee.startsWith('EdgeInsets.') ||
                callee.startsWith('EdgeInsetsDirectional.') ||
                _radii.contains(callee))) {
          for (final Expression a in positionalOf(args)) {
            flag(a, '`$callee(`');
          }
          for (final MapEntry<String, Expression> e in named.entries) {
            flag(e.value, '`$callee(${e.key}:)`');
          }
        }
        if (callee == 'Duration') {
          for (final String unit in _motionUnits) {
            final Expression? v = named[unit];
            if (v != null) {
              flag(v, '`Duration($unit:)`');
            }
          }
        }
        if (callee == 'SizedBox') {
          for (final String name in _boxNames) {
            final Expression? v = named[name];
            if (v != null) {
              flag(v, '`SizedBox($name:)`');
            }
          }
        }
        for (final String name in _anyCallNames) {
          final Expression? v = named[name];
          if (v != null) {
            flag(v, '`$name:`');
          }
        }
      }),
    );
    return out;
  }
}
