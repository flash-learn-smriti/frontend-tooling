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
  const HardCodedLayoutRule()
    : super(
        id: 'smriti/hard-coded-layout',
        covers: const <String>[
          'smriti/hard-coded-layout',
          'EdgeInsets.all(',
          'BorderRadius.circular',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final CompilationUnit compilation = unit!;
    final _LayoutScan scan = _LayoutScan(
      (Expression value, String message) =>
          at(path, compilation, value, message),
    );
    compilation.accept(
      CallVisitor((AstNode node, String? callee, ArgumentList args) {
        if (!inTopLevelConst(node)) {
          scan.visitCall(callee ?? _prefixedTypeName(node), args);
        }
      }),
    );
    return scan.out;
  }
}

class _LayoutScan {
  _LayoutScan(this._report);

  final LintViolation Function(Expression value, String message) _report;
  final List<LintViolation> out = <LintViolation>[];

  void visitCall(String? callee, ArgumentList args) {
    final Map<String, Expression> named = namedOf(args);
    if (callee != null && _isPaddingOrRadius(callee)) {
      for (final Expression a in positionalOf(args)) {
        _flag(a, '`$callee(`');
      }
      _flagNamed(named, named.keys, (String key) => '`$callee($key:)`');
    }
    if (callee == 'Duration') {
      _flagNamed(named, _motionUnits, (String unit) => '`Duration($unit:)`');
    }
    if (callee == 'SizedBox') {
      _flagNamed(named, _boxNames, (String name) => '`SizedBox($name:)`');
    }
    _flagNamed(named, _anyCallNames, (String name) => '`$name:`');
  }

  void _flag(Expression value, String where) {
    if (!isNonZeroNumber(value)) {
      return;
    }
    out.add(
      _report(
        value,
        'literal ${value.toSource()} in $where; use a '
        '`UiConfig` constant or a purpose-named top-level const '
        '(placement: design_system#Non-negotiables)',
      ),
    );
  }

  void _flagNamed(
    Map<String, Expression> named,
    Iterable<String> names,
    String Function(String name) where,
  ) {
    for (final String name in names) {
      final Expression? value = named[name];
      if (value != null) {
        _flag(value, where(name));
      }
    }
  }
}

String? _prefixedTypeName(AstNode node) => switch (node) {
  MethodInvocation(
    target: SimpleIdentifier(),
    methodName: SimpleIdentifier(:final String name),
  )
      when name.isNotEmpty && name[0].toUpperCase() == name[0] =>
    name,
  _ => null,
};

bool _isPaddingOrRadius(String callee) =>
    callee.startsWith('EdgeInsets.') ||
    callee.startsWith('EdgeInsetsDirectional.') ||
    _radii.contains(callee);
