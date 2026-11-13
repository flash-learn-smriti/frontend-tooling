---
id: 04-01
title: "Counting an edit's changed lines"
packages: [tool/agentctl]
tdd: strict
version: 0.87.0
decisions: [D5]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/changed_lines.dart
stubs: |
  // lib/src/plan/domain/changed_lines.dart
  /// Lines added plus lines removed between [before] and [after], by a
  /// longest-common-subsequence line diff; lines split by `LineSplitter`.
  int changedLines(String before, String after) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/changed_lines_test.dart
    cases:
      - "identical texts change 0 lines (A10)"
      - "one replaced line changes 2 lines (A10)"
      - "three appended lines change 3 lines (A10)"
      - "a 5-line text against an empty one changes 5 lines (A10)"
      - "two swapped lines change 2 lines (A10)"
      - "over 200 seeded random pairs the count is symmetric, 0 against itself and at most both line counts summed (A10)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/changed_lines_test.dart"
forbid: ['\bprint\(', 'dart:io', '\bProcess\.']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): count the lines an edit changes"
---
# 04-01 · Changed lines

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

The size limit of an amendment can be measured: one pure function counts the lines an edit adds
and removes (A10).

## Do

- `lib/src/plan/domain/changed_lines.dart`: `changedLines` of the stubs. Split both texts with
  `const LineSplitter().convert`, compute the length of their longest common subsequence of
  lines with the usual dynamic-programming table, and return
  `before.length + after.length - 2 * lcs`.
- Tests call `changedLines` on string literals only: `'a\nb\nc'` against itself (0), against
  `'a\nx\nc'` (2), against `'a\nb\nc\nd\ne\nf'` (3), a 5-line text against `''` (5), and
  `'a\nb'` against `'b\na'` (2). The property case loops over `Random(7)` pairs of up to 12
  lines drawn from `a`–`d` (agentctl has no `fuzz_support`).

## Don't

- Don't add a package (no `diff_match_patch`): the step declares no `deps:`.
- Don't shell out to `git diff`: the function is pure.
