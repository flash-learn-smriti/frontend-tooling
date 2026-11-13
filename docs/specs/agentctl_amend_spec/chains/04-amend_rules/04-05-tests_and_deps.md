---
id: 04-05
title: "What tests: and deps: may become"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D8]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/amendment_rules.dart
stubs: |
  // lib/src/plan/domain/amendment_rules.dart
  /// An issue when the `file:` list of `tests:` differs, in order.
  List<String> amendedTestsIssues(Step before, Step after) =>
      throw UnimplementedError('tdd-stub');
  /// In the [disputed] step, an issue unless `deps:` only gained `add:`
  /// entries; in a later step, none.
  List<String> amendedDepsIssues(
    Step before,
    Step after, {
    required bool disputed,
  }) => throw UnimplementedError('tdd-stub');
  /// The `add:` entries [after] has and [before] lacks, by package, each
  /// package's in its own order; a package with none is left out.
  Map<String, List<String>> addedDeps(Step before, Step after) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/amendment_rules_test.dart
    cases:
      - "renaming, adding or dropping a case has no issue (A8)"
      - "an added, removed, renamed or reordered test file is refused (A8)"
      - "a new add: entry in the disputed step has no issue and is the added dep (A8)"
      - "a dropped add: entry or a changed remove: in the disputed step is refused (A8)"
      - "any deps: change in a later step has no issue (A8)"
      - "unchanged deps add nothing (A8)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/amendment_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): an amendment changes test cases and adds deps only"
---
# 04-05 · Tests and deps

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

An amendment may rename or add test cases and add a missing dependency, but never change the
test files or drop a planned dependency in the step whose deps phase already ran (A8).

## Do

- `lib/src/plan/domain/amendment_rules.dart`: add the three functions of the stubs.
  `amendedTestsIssues` compares `[for (final t in s.tests) t.file]`.
  `amendedDepsIssues` compares `Step.deps` per package: with `disputed`, every package's
  `remove` list must be equal and every old `add` entry must still be in the new list.
- The issue texts are the test-files and deps texts of the amendment limits, `<path>` being
  `after.path`.
- Tests reuse `_source`, `_parse` and `_edit` from step 04-04 in the same file. The added dep
  of the third case is `collection:^1.19.0`, and `addedDeps` returns exactly
  `{'tool/agentctl': ['collection:^1.19.0']}`, and `{}` when nothing was added.

## Don't

- Don't judge any other key: step 04-04 does.
- Don't let `addedDeps` return entries that only moved within the list.
