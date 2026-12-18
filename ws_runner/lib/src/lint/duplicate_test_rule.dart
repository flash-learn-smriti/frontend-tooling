import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

/// `smriti/duplicate-test`: no two cases in one group, or one `main`, have the
/// same body; the later one is a copy the earlier one already covers.
class DuplicateTestRule extends TestLintRule {
  @override
  String get id => 'smriti/duplicate-test';

  @override
  List<String> get covers => const <String>[
    'smriti/duplicate-test',
    'same body',
  ];

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (_fewerThanTwoTests(source)) {
      return const <LintViolation>[];
    }
    final _Cases v = _Cases();
    unit!.accept(v);
    final List<LintViolation> found = <LintViolation>[];
    final Map<FunctionBody, Map<String, MethodInvocation>> earliest =
        <FunctionBody, Map<String, MethodInvocation>>{};
    for (final MethodInvocation call in v.found) {
      final Expression? name = _nameArgument(call);
      final String? key = _bodyKey(call);
      final FunctionBody? scope = call.thisOrAncestorOfType<FunctionBody>();
      if (name == null || key == null || scope == null) {
        continue;
      }
      final Map<String, MethodInvocation> cases = earliest.putIfAbsent(
        scope,
        () => <String, MethodInvocation>{},
      );
      final MethodInvocation? first = cases[key];
      if (first == null) {
        cases[key] = call;
        continue;
      }
      found.add(
        at(
          path,
          unit,
          name,
          "same body as '${_label(first)}' (line ${lineOf(unit, first)}): "
          'no change can fail one and pass the other; delete one',
        ),
      );
    }
    return found;
  }
}

bool _fewerThanTwoTests(String source) {
  final int first = source.indexOf('test');
  return first < 0 || source.indexOf('test', first + 4) < 0;
}

Expression? _nameArgument(MethodInvocation call) {
  final List<Expression> args = positionalArguments(call);
  return args.isEmpty ? null : args.first;
}

String _label(MethodInvocation call) {
  final Expression name = _nameArgument(call)!;
  return name is SimpleStringLiteral ? name.value : name.toSource();
}

String? _bodyKey(MethodInvocation call) {
  final List<Expression> args = positionalArguments(call);
  if (args.length < 2 || args[1] is! FunctionExpression) {
    return null;
  }
  final FunctionBody body = (args[1] as FunctionExpression).body;
  if (body is BlockFunctionBody && body.block.statements.isEmpty) {
    return null;
  }
  final Iterable<String> options = <String>[
    for (final Argument arg in call.argumentList.arguments.skip(2))
      arg.toSource(),
  ];
  return '${_tokens(body)}|${options.join(',')}';
}

String _tokens(FunctionBody body) {
  final StringBuffer buffer = StringBuffer();
  final Token end = body.endToken;
  for (Token? t = body.beginToken; t != null; t = t.next) {
    buffer
      ..write(t.lexeme)
      ..write(' ');
    if (identical(t, end)) {
      break;
    }
  }
  return buffer.toString();
}

class _Cases extends RecursiveAstVisitor<void> {
  final List<MethodInvocation> found = <MethodInvocation>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    if (node.target == null && (name == 'test' || name == 'testWidgets')) {
      found.add(node);
    }
    super.visitMethodInvocation(node);
  }
}
