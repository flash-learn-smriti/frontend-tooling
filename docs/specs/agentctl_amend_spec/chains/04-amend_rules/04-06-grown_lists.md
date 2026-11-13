---
id: 04-06
title: "files: and passes_at_red: may only grow, files: within its cap"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D8]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/amendment_rules.dart
stubs: |
  // lib/src/plan/domain/amendment_rules.dart
  /// Issues when [after] drops an entry [before] has from `files:` or
  /// `passes_at_red:`, or lists more than `maxFiles` files.
  List<String> grownListIssues(Step before, Step after) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/amendment_rules_test.dart
    cases:
      - "a new files: entry and a new passes_at_red: case have no issue (A8)"
      - "a dropped or replaced files: entry is refused (A8)"
      - "a dropped passes_at_red: case is refused (A8)"
      - "reordered entries of either list have no issue (A8)"
      - "files: grown past three entries is refused with its count (A8)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/amendment_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): an amendment only adds files and passing cases"
---
# 04-06 · Grown lists

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

A gate dispute can be settled by naming what the step forgot: a file the **Do** list forces to
change, or a case an earlier step already made pass. The plan's own entries never go, and
`files:` stays within the step-size cap (A8).

## Do

- `lib/src/plan/domain/amendment_rules.dart`: add `grownListIssues` of the stubs. Over
  `Step.files` and `Step.passesAtRed`, every entry of `before` must be in `after` (order does not
  matter). Then `after.files.length` must be at most `maxFiles`
  (`lib/src/plan/domain/step_size_rules.dart`).
- The issue texts are the grown-lists and files-cap texts of the amendment limits, in that order,
  `<path>` being `after.path`.
- Tests reuse `_source`, `_parse` and `_edit` from step 04-04 in the same file. The cap case adds
  two files to `_source`'s two, and expects `files: lists 4 files, at most 3` in its issue.

## Don't

- Don't judge any other key: steps 04-04 and 04-05 do.
- Don't check that a new `passes_at_red:` entry is a case of the step: plan-check does, after the
  edit is written (D17).
