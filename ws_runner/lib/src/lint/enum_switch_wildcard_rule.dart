import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/enum-switch-wildcard`: a `switch` whose case constants are
/// `…Enum.<value>` has no `_` or `default` arm, so a new value fails to
/// compile instead of falling through.
class EnumSwitchWildcardRule extends StructureRule {
  @override
  String get id => 'smriti/enum-switch-wildcard';

  @override
  String get guide => namingLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/enum-switch-wildcard',
    'wildcard arm',
    'default arm',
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
    final _Switches v = _Switches();
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode arm in v.wildcards)
        at(
          path,
          unit,
          arm,
          'a switch over an enum lists every value; drop the `_`/`default` '
          'arm so a new value is a compile error',
        ),
    ];
  }
}

bool _isWildcard(DartPattern p) =>
    p is WildcardPattern && p.type == null && p.keyword == null;

bool _isEnumConstant(DartPattern p) => switch (p) {
  ConstantPattern(:final Expression expression) =>
    expression is PrefixedIdentifier && expression.prefix.name.endsWith('Enum'),
  LogicalOrPattern(
    :final DartPattern leftOperand,
    :final DartPattern rightOperand,
  ) =>
    _isEnumConstant(leftOperand) || _isEnumConstant(rightOperand),
  ParenthesizedPattern(:final DartPattern pattern) => _isEnumConstant(pattern),
  _ => false,
};

bool _namesEnum(Iterable<DartPattern> patterns) =>
    patterns.any(_isEnumConstant);

class _Switches extends RecursiveAstVisitor<void> {
  final List<AstNode> wildcards = <AstNode>[];

  @override
  void visitSwitchStatement(SwitchStatement node) {
    final List<DartPattern> patterns = <DartPattern>[
      for (final SwitchMember m in node.members)
        if (m is SwitchPatternCase) m.guardedPattern.pattern,
    ];
    if (_namesEnum(patterns)) {
      for (final SwitchMember m in node.members) {
        if (m is SwitchDefault ||
            (m is SwitchPatternCase &&
                m.guardedPattern.whenClause == null &&
                _isWildcard(m.guardedPattern.pattern))) {
          wildcards.add(m);
        }
      }
    }
    super.visitSwitchStatement(node);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    final List<DartPattern> patterns = <DartPattern>[
      for (final SwitchExpressionCase c in node.cases) c.guardedPattern.pattern,
    ];
    if (_namesEnum(patterns)) {
      for (final SwitchExpressionCase c in node.cases) {
        if (c.guardedPattern.whenClause == null &&
            _isWildcard(c.guardedPattern.pattern)) {
          wildcards.add(c);
        }
      }
    }
    super.visitSwitchExpression(node);
  }
}
