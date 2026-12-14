import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _declaration = RegExp(
  r'''^\s*(?:testWidgets|goldenTest|blocTest|group|test)(?:<[^(]*>)?\(\s*(['"])((?:\\.|(?!\1).)*)\1''',
);

/// `smriti/deleted-tests`: a removed test or group must come back somewhere
/// in the change, or be listed under the step's `removes.tests`.
///
/// ponytail: only a declaration whose string-literal name sits on the same
/// line as its call is seen.
class DeletedTestsRule extends ChangeRule {
  @override
  String get id => 'smriti/deleted-tests';

  @override
  String get guide => 'docs/guides/testing.md#Lint rules';

  @override
  List<String> get covers => const <String>['smriti/deleted-tests'];

  @override
  List<LintViolation> check(ChangeSet change) {
    final Set<String> kept = <String>{
      ...?change.step?.tests,
      for (final FileChange file in change.files)
        if (_isTestFile(file.path))
          for (final ChangedLine line in file.added) ?_name(line.text),
    };
    return <LintViolation>[
      for (final FileChange file in change.files)
        if (_isTestFile(file.path) && !_wholeFileRemoved(file, change.step))
          for (final ChangedLine line in file.removed)
            if (_name(line.text) case final String name
                when !kept.contains(name))
              violation(
                file.path,
                line.line,
                'test "$name" was deleted; restore it, or list it under the '
                "step's removes.tests",
              ),
    ];
  }

  static bool _wholeFileRemoved(FileChange file, StepAllowances? step) =>
      file.deleted &&
      (step?.removesFiles.contains(file.path) == true ||
          step?.removesFiles.contains(file.oldPath) == true);

  static bool _isTestFile(String path) =>
      path.endsWith('.dart') &&
      (path.startsWith('test/') ||
          path.startsWith('integration_test/') ||
          path.contains('/test/') ||
          path.contains('/integration_test/'));

  static String? _name(String text) => _declaration.firstMatch(text)?.group(2);
}
