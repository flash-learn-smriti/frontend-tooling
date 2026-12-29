import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

const Set<String> _wrappers = <String>{'Right', 'Left', 'Some', 'Option.of'};

/// `smriti/identity-expected`: the expected side of an `expect` doesn't wrap
/// a collection or record literal in `Right`/`Left`/`Some`/`Option.of`, and
/// isn't a record literal holding a collection literal: `==` on those
/// compares the collection by identity.
class IdentityExpectedRule extends TestLintRule {
  const IdentityExpectedRule()
    : super(
        id: 'smriti/identity-expected',
        covers: const <String>[
          'smriti/identity-expected',
          'compares it by identity',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('expect')) {
      return const <LintViolation>[];
    }
    final CompilationUnit compilation = unit!;
    final List<LintViolation> out = <LintViolation>[];
    for (final (MethodInvocation call, _, Expression matcher) in expectCalls(
      compilation,
    )) {
      final LintViolation? found = _violationFor(
        path,
        compilation,
        call,
        _unwrapEquals(matcher),
      );
      if (found != null) {
        out.add(found);
      }
    }
    return out;
  }

  LintViolation? _violationFor(
    String path,
    CompilationUnit unit,
    MethodInvocation call,
    Expression expected,
  ) {
    final String? wrapper = _collectionWrapper(expected);
    if (wrapper != null) {
      return at(
        path,
        unit,
        call,
        '$wrapper(…) around a collection or record compares it by '
        'identity; unwrap the result (`getOrElse`/`fold`) and compare the '
        'value, or match it with `isRightThat`/`isLeftThat`/`isSomeThat`/'
        '`isNone` from test_support',
      );
    }
    if (_isRecordHoldingCollection(expected)) {
      return at(
        path,
        unit,
        call,
        'a record holding a collection literal compares it by identity; '
        'destructure the record and compare each field',
      );
    }
    return null;
  }
}

String? _collectionWrapper(Expression expected) {
  final String? wrapper = calleeName(expected);
  final ArgumentList? args = callArguments(expected);
  if (wrapper == null || !_wrappers.contains(wrapper) || args == null) {
    return null;
  }
  if (args.arguments.length != 1) {
    return null;
  }
  final Argument first = args.arguments.first;
  if (first is! Expression) {
    return null;
  }
  return _isCollection(first) || first is RecordLiteral ? wrapper : null;
}

bool _isRecordHoldingCollection(Expression expected) =>
    expected is RecordLiteral &&
    expected.fields.any(
      (RecordLiteralField f) => _isCollection(f.fieldExpression),
    );

Expression _unwrapEquals(Expression e) {
  if (!_isBareEqualsCall(e)) {
    return e;
  }
  final Argument arg = (e as MethodInvocation).argumentList.arguments.first;
  return arg is Expression ? arg : e;
}

bool _isBareEqualsCall(Expression e) =>
    e is MethodInvocation &&
    e.target == null &&
    e.methodName.name == 'equals' &&
    e.argumentList.arguments.length == 1;

bool _isCollection(Expression e) => e is ListLiteral || e is SetOrMapLiteral;
