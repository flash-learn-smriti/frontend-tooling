---
id: 04-07
title: "An amendment keeps the step's outline"
packages: [tool/agentctl]
tdd: strict
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/amendment_rules.dart
stubs: |
  // lib/src/plan/domain/amendment_rules.dart
  /// Issues when the body text above the first `## ` heading, or the list of
  /// `## ` headings, differs between [before] and [after].
  List<String> amendedBodyIssues(Step before, Step after) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/amendment_rules_test.dart
    cases:
      - "changes inside Goal, Do and Don't have no issue (A9)"
      - "a changed H1 or Part of line is refused (A9)"
      - "an added or a removed ## heading is refused (A9)"
      - "a renamed or reordered ## heading is refused (A9)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/amendment_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): an amendment keeps the step's outline"
---
# 04-07 · Amended body

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

An amendment changes text inside the step's sections, never the step's title lines or its
sections (A9).

## Do

- `lib/src/plan/domain/amendment_rules.dart`: add `amendedBodyIssues` of the stubs. Over
  `Step.body` split by `LineSplitter`, the headings are the lines starting with `## `, compared
  as a list. The text above them is the lines before the first heading (all lines when there is
  none), compared as a list.
- Issue texts are the two body texts of the amendment limits, `<path>` being `after.path`;
  the outline issue comes first when both apply.
- Tests reuse `_source`, `_parse` and `_edit` from step 04-04.

## Don't

- Don't compare `###` or deeper headings: a Do bullet may gain one.
- Don't trim lines before comparing: a changed line is a change.
