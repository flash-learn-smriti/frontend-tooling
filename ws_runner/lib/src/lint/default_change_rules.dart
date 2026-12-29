import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/deleted_tests_rule.dart';
import 'package:ws_runner/src/lint/do_deletions_rule.dart';
import 'package:ws_runner/src/lint/inner_test_declared_rule.dart';
import 'package:ws_runner/src/lint/ponytail_removed_rule.dart';
import 'package:ws_runner/src/lint/prompt_stub_rule.dart';
import 'package:ws_runner/src/lint/step_scope_rule.dart';
import 'package:ws_runner/src/lint/version_bump_rule.dart';

/// The change rules `ws lint` runs, sorted by id.
List<ChangeRule> defaultChangeRules({HostConfig config = HostConfig.empty}) =>
    <ChangeRule>[
      const DeletedTestsRule(),
      const DoDeletionsRule(),
      const InnerTestDeclaredRule(),
      const PonytailRemovedRule(),
      PromptStubRule(promptDir: config.lint.promptDir),
      const StepScopeRule(),
      const VersionBumpRule(),
    ];
