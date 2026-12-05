import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

const String _promptRoot = 'tool/agentctl/prompts/';
const String _stubMarker = 'tdd-stub';

/// `smriti/prompt-stub`: an agentctl prompt the step doesn't list must not
/// gain a literal stub marker.
class PromptStubRule extends ChangeRule {
  @override
  String get id => 'smriti/prompt-stub';

  @override
  String get guide => 'docs/guides/planning.md#Step files';

  @override
  List<String> get covers => const <String>[
    'smriti/prompt-stub',
    'stub markers out of',
  ];

  @override
  List<LintViolation> check(ChangeSet change) {
    final StepAllowances? step = change.step;
    if (step == null) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final FileChange file in change.files)
        if (file.path.startsWith(_promptRoot) &&
            !step.files.contains(file.path))
          for (final ChangedLine line in file.added)
            if (line.text.contains(_stubMarker))
              violation(
                file.path,
                line.line,
                'a literal stub marker in `${file.path}` trips the green '
                "gate's stub scan; list the prompt in the step's files:",
              ),
    ];
  }
}
