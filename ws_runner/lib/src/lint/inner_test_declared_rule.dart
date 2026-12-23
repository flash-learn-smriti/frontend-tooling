import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// `smriti/inner-test-declared`: under a step, a test outside `test/boundary/`
/// that the change gives an import of its own package's `src/` is an inner
/// test, and its `tests:` entry must say why with an `inner:` reason. Without
/// a step the rule reports nothing.
class InnerTestDeclaredRule extends ChangeRule {
  @override
  String get id => 'smriti/inner-test-declared';

  @override
  String get guide => 'docs/guides/testing.md#Boundary and inner tests';

  @override
  List<String> get covers => const <String>['smriti/inner-test-declared'];

  @override
  List<LintViolation> check(ChangeSet change) {
    final StepAllowances? step = change.step;
    if (step == null) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final FileChange file in change.files) ?_innerViolation(file, step),
    ];
  }

  static final RegExp _testPath = RegExp(
    r'^(apps|packages)/([^/]+)/test/(.+)_test\.dart$',
  );

  LintViolation? _innerViolation(FileChange file, StepAllowances step) {
    final RegExpMatch? match = _testPath.firstMatch(file.path);
    if (match == null ||
        file.deleted ||
        step.innerTests.containsKey(file.path)) {
      return null;
    }
    final String pkg = match.group(2)!;
    if (file.path.startsWith('${match.group(1)}/$pkg/test/boundary/')) {
      return null;
    }
    final RegExp srcImport = RegExp(
      "^\\s*import\\s+['\"]package:${RegExp.escape(pkg)}/src/",
    );
    for (final ChangedLine line in file.added) {
      if (srcImport.hasMatch(line.text)) {
        return violation(
          file.path,
          line.line,
          'imports package:$pkg/src/ but the step does not declare ${file.path} '
          'inner: give its tests: entry an inner: reason, or test through the '
          'barrel under test/boundary/',
        );
      }
    }
    return null;
  }
}
