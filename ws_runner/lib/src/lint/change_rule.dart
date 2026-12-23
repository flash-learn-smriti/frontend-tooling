import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/deleted_tests_rule.dart';
import 'package:ws_runner/src/lint/do_deletions_rule.dart';
import 'package:ws_runner/src/lint/inner_test_declared_rule.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ponytail_removed_rule.dart';
import 'package:ws_runner/src/lint/prompt_stub_rule.dart';
import 'package:ws_runner/src/lint/step_scope_rule.dart';
import 'package:ws_runner/src/lint/version_bump_rule.dart';

/// A deterministic check over a change compared with its base.
abstract class ChangeRule implements LessonCovering {
  /// `smriti/<name>`.
  @override
  String get id;

  @override
  List<String> get covers => const <String>[];

  /// The guide section the rule enforces: `docs/guides/<file>.md#<Heading>`.
  String get guide;

  List<LintViolation> check(ChangeSet change);

  LintViolation violation(String path, int line, String message) =>
      LintViolation(
        rule: id,
        path: path,
        line: line,
        message: message,
        guide: guide,
      );
}

/// The change rules `ws lint` runs, sorted by id.
List<ChangeRule> defaultChangeRules({HostConfig config = HostConfig.empty}) =>
    <ChangeRule>[
      DeletedTestsRule(),
      DoDeletionsRule(),
      InnerTestDeclaredRule(),
      PonytailRemovedRule(),
      PromptStubRule(promptDir: config.lint.promptDir),
      StepScopeRule(),
      VersionBumpRule(),
    ];
