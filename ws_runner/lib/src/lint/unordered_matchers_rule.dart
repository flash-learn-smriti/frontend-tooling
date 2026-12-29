import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

const Set<String> _loose = <String>{
  'unorderedEquals',
  'containsAll',
  'anyElement',
};

/// `smriti/unordered-matchers`: `unorderedEquals`, `containsAll` and
/// `anyElement` each need a `lint-allow` stating why order doesn't matter.
class UnorderedMatchersRule extends TestLintRule {
  const UnorderedMatchersRule()
    : super(
        id: 'smriti/unordered-matchers',
        covers: const <String>[
          'smriti/unordered-matchers',
          'unorderedEquals',
          'containsAll',
          'anyElement',
        ],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!_loose.any(source.contains)) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final MethodInvocation m in topLevelCalls(unit!, _loose))
        at(
          path,
          unit,
          m,
          '${m.methodName.name} hides order and extra elements; assert the '
          'exact ordered value, or add `// lint-allow: $id — <why order '
          "doesn't matter>`",
        ),
    ];
  }
}
