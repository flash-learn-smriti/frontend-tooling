---
id: 04-08
title: "Every limit of an amendment, and its size"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D5, D8]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/amendment_rules.dart
stubs: |
  // lib/src/plan/domain/amendment_rules.dart
  /// The most lines an amendment may change, over all its edits.
  const amendLineLimit = 40;
  /// Every issue with [edits] (new content by path) of [disputed] in [plan],
  /// given [before] (the current content of each edited path that exists).
  List<String> amendmentIssues(
    Plan plan,
    Step disputed,
    Map<String, String> before,
    Map<String, String> edits,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/amendment_rules_test.dart
    cases:
      - "an edit of the disputed step and a later step within the limits has no issue (A10)"
      - "edits changing 40 lines in all have no issue (A10)"
      - "edits changing 41 lines in all are refused (A10)"
      - "an edit that does not parse is refused (A7)"
      - "issues of every rule are collected, the path issues first (A6, A8)"
      - "an edit equal to the file changes nothing (A10)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/amendment_rules_test.dart test/plan/domain/changed_lines_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): judge an amendment against all its limits"
---
# 04-08 · Amendment issues

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

One call judges a whole amendment: its paths, each edited file, and the lines it changes in
all (A6, A7, A10).

## Do

- `lib/src/plan/domain/amendment_rules.dart`: add `amendLineLimit` and `amendmentIssues` of the
  stubs. First come `amendmentPathIssues(plan, disputed, edits.keys)`. Then, per edit in order,
  for a path that passed and has a `before` entry, the edit is parsed with `Step.parse`:
  - when its `issues` are not empty, the parse issue of the amendment limits;
  - otherwise the issues of `amendedKeyIssues`, `amendedTestsIssues`,
    `amendedDepsIssues(disputed: path == disputed.path)`, `grownListIssues` and
    `amendedBodyIssues`, in that order.
- Last, when the sum of `changedLines(before[path]!, content)` over the edits that parsed exceeds
  `amendLineLimit`, the size issue of the amendment limits.
- Tests build the plan with `planOf` over `_parse`d steps; 01-03 is
  `_parse(_edit('id: 01-02', 'id: 01-03'), path: 'docs/specs/topic/chains/01-a/01-03-a.md')`. To control the counts, the edits
  append lines inside `## Do` of 01-02 and 01-03: 20 + 20 lines is 40; 20 + 21 is 41.
- The parse case's edit has no frontmatter (`'# no frontmatter'`). The collecting case pairs an
  edit of `docs/specs/topic/plan.md` with an edit of 01-02 that changes `stubs:` and drops a
  `files:` entry.

## Don't

- Don't count lines of an edit whose path was refused or that has no `before`.
- Don't read the workspace: the caller passes `before`.
