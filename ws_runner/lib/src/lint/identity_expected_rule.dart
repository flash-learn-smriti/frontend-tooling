import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

const Set<String> _wrappers = <String>{'Right', 'Left', 'Some', 'Option.of'};

/// `smriti/identity-expected`: the expected side of an `expect` doesn't wrap
/// a collection or record literal in `Right`/`Left`/`Some`/`Option.of`, and
/// isn't a record literal holding a collection literal: `==` on those
/// compares the collection by identity.
class IdentityExpectedRule extends TestLintRule {
  @override
  String get id => 'smriti/identity-expected';

  @override
  List<String> get covers => const <String>[
    'smriti/identity-expected',
    'compares it by identity',
  ];

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('expect')) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (final (MethodInvocation call, _, Expression matcher) in expectCalls(
      unit!,
    )) {
      final Expression expected = _unwrapEquals(matcher);
      final String? wrapper = calleeName(expected);
      final ArgumentList? args = callArguments(expected);
      if (wrapper != null &&
          _wrappers.contains(wrapper) &&
          args != null &&
          args.arguments.length == 1 &&
          args.arguments.first is Expression &&
          (_isCollection(args.arguments.first as Expression) ||
              args.arguments.first is RecordLiteral)) {
        out.add(
          at(
            path,
            unit,
            call,
            '$wrapper(…) around a collection or record compares it by '
            'identity; unwrap the result (`getOrElse`/`fold`) and compare the '
            'value, or match it with `isRightThat`/`isLeftThat`/`isSomeThat`/'
            '`isNone` from test_support',
          ),
        );
      } else if (expected is RecordLiteral &&
          expected.fields.any(
            (RecordLiteralField f) => _isCollection(f.fieldExpression),
          )) {
        out.add(
          at(
            path,
            unit,
            call,
            'a record holding a collection literal compares it by identity; '
            'destructure the record and compare each field',
          ),
        );
      }
    }
    return out;
  }
}

Expression _unwrapEquals(Expression e) {
  if (e is MethodInvocation &&
      e.target == null &&
      e.methodName.name == 'equals' &&
      e.argumentList.arguments.length == 1 &&
      e.argumentList.arguments.first is Expression) {
    return e.argumentList.arguments.first as Expression;
  }
  return e;
}

bool _isCollection(Expression e) => e is ListLiteral || e is SetOrMapLiteral;
