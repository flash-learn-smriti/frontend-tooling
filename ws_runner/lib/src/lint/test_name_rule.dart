import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

const Set<String> _caseFunctions = <String>{
  'test',
  'testWidgets',
  'blocTest',
  'goldenTest',
};
const int maxTestNameLength = 100;
final RegExp _tagGroup = RegExp(r'\(([^()]*)\)');
final RegExp _tag = RegExp(r'^[A-Z]{1,3}\d+[a-z]?$');
final RegExp _tagSplit = RegExp(r'[,\s]+');
final RegExp _kName = RegExp('^_?k[A-Z0-9]');

/// `smriti/test-name`: a case name is written out as one string literal
/// (adjacent literals and interpolated loop values are fine) of at most
/// [maxTestNameLength] characters, citing no spec tag.
class TestNameRule extends TestLintRule {
  @override
  String get id => 'smriti/test-name';

  @override
  List<String> get covers => const <String>[
    'smriti/test-name',
    'cites a spec tag',
  ];

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final Set<String> constants = <String>{
      for (final TopLevelVariableDeclaration d
          in unit!.declarations.whereType<TopLevelVariableDeclaration>())
        if (d.variables.isConst || d.variables.isFinal)
          for (final VariableDeclaration v in d.variables.variables)
            v.name.lexeme,
    };
    final List<LintViolation> out = <LintViolation>[];
    for (final MethodInvocation call in topLevelCalls(unit, _caseFunctions)) {
      final List<Expression> args = positionalArguments(call);
      if (args.isEmpty) {
        continue;
      }
      final String? why = _why(args.first, constants);
      if (why != null) {
        out.add(at(path, unit, args.first, why));
      }
    }
    return out;
  }

  String? _why(Expression name, Set<String> constants) {
    final String? text = _staticText(name, constants);
    if (text == null) {
      return 'the name is computed (`${_short(name.toSource())}`); write it '
          'out as a string literal';
    }
    if (text.length > maxTestNameLength) {
      return 'name is ${text.length} characters; keep it at most '
          '$maxTestNameLength, and move detail into the assertion';
    }
    final RegExpMatch? cited = _firstTagGroup(text);
    if (cited != null) {
      return 'case name cites (${cited.group(1)}); specs are deleted once a '
          "feature lands: name the behaviour, and record the acceptance example in the step's covers:";
    }
    return null;
  }
}

RegExpMatch? _firstTagGroup(String text) {
  for (final RegExpMatch m in _tagGroup.allMatches(text)) {
    final List<String> items = m.group(1)!.split(_tagSplit);
    if (items.every(_tag.hasMatch)) {
      return m;
    }
  }
  return null;
}

String _short(String s) => s.length <= 40 ? s : '${s.substring(0, 37)}...';

String? _staticText(Expression e, Set<String> constants) => switch (e) {
  SimpleStringLiteral(:final String value) => value,
  AdjacentStrings(:final List<StringLiteral> strings) => () {
    final StringBuffer b = StringBuffer();
    for (final StringLiteral s in strings) {
      final String? part = _staticText(s, constants);
      if (part == null) {
        return null;
      }
      b.write(part);
    }
    return b.toString();
  }(),
  StringInterpolation(:final List<InterpolationElement> elements) => () {
    final StringBuffer b = StringBuffer();
    for (final InterpolationElement el in elements) {
      switch (el) {
        case InterpolationString(:final String value):
          b.write(value);
        case InterpolationExpression(:final Expression expression):
          if (_isConstant(expression, constants)) {
            return null;
          }
      }
    }
    return b.toString();
  }(),
  SimpleIdentifier(:final String name) =>
    _kName.hasMatch(name) || constants.contains(name) ? null : '',
  ParenthesizedExpression(:final Expression expression) => _staticText(
    expression,
    constants,
  ),
  MethodInvocation() => null,
  _ => '',
};

bool _isConstant(Expression e, Set<String> constants) =>
    e is MethodInvocation ||
    (e is SimpleIdentifier &&
        (_kName.hasMatch(e.name) || constants.contains(e.name)));
