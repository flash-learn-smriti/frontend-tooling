import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/double_swap.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/removed_cases.dart';

/// `smriti/step-scope`: a step edits no existing test it doesn't list, and
/// nothing its `Don't` list forbids. A `tdd: refactor` step is exempt from the
/// existing-test part only, and so is an edit that only swaps a test double
/// for an import of the shared one ([isDoubleSwap]) or that only removes the
/// cases `removes.tests` names ([onlyRemovesListedTests]). A test file an
/// earlier step of the chain listed may be edited while that step's cases stay
/// intact ([keepsNamedCases]).
class StepScopeRule extends ChangeRule {
  @override
  String get id => 'smriti/step-scope';

  @override
  String get guide => 'docs/guides/planning.md#Step files';

  @override
  List<String> get covers => const <String>[
    'smriti/step-scope',
    "Files and Don't lists",
  ];

  @override
  List<LintViolation> check(ChangeSet change) {
    final StepAllowances? step = change.step;
    if (step == null) {
      return const <LintViolation>[];
    }
    final Set<String> listed = <String>{
      ...step.files,
      ...step.testFiles,
      ...step.goldens,
    };
    return <LintViolation>[
      for (final FileChange file in change.files) ...<LintViolation>[
        if (_editsUnlistedTest(file, step, listed))
          violation(
            file.path,
            _firstLine(file),
            "edits existing test `${file.path}`, which the step doesn't list "
            'in tests:, files: or goldens:',
          ),
        if (step.dontPaths.any((String d) => _forbids(d, file.path)))
          violation(
            file.path,
            1,
            "the step's Don't list forbids changing `${file.path}`",
          ),
      ],
    ];
  }

  static bool _editsUnlistedTest(
    FileChange file,
    StepAllowances step,
    Set<String> listed,
  ) =>
      !step.refactor &&
      _isExistingTestEdit(file) &&
      !listed.contains(file.path) &&
      !_isExempt(file, step);

  static bool _isExistingTestEdit(FileChange file) =>
      !file.created && !file.deleted && _isTest(file.path);

  static bool _isExempt(FileChange file, StepAllowances step) =>
      isDoubleSwap(file) ||
      onlyRemovesListedTests(file, step.tests) ||
      _keepsChainCases(file, step);

  static bool _keepsChainCases(FileChange file, StepAllowances step) {
    final List<String>? cases = step.chainTests[file.path];
    return cases != null && keepsNamedCases(file, cases);
  }

  static bool _forbids(String entry, String path) =>
      path == entry || (entry.endsWith('/') && path.startsWith(entry));

  static bool _isTest(String path) =>
      path.endsWith('_test.dart') &&
      (path.startsWith('test/') ||
          path.startsWith('integration_test/') ||
          path.contains('/test/') ||
          path.contains('/integration_test/'));

  static int _firstLine(FileChange file) {
    if (file.added.isNotEmpty) {
      return file.added.first.line;
    }
    return file.removed.isNotEmpty ? file.removed.first.line : 1;
  }
}
