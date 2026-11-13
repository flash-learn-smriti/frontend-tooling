---
id: 07-02
title: "ReviewDiffs"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/review_diffs_test.dart
    cases:
      - "qualityBatches asks git for the changed names since the base excluding generated files and lockfiles, and two files with 30000-character diffs make two batches (A15)"
      - "diffOf fences the diff of the files since the base and cuts one over the cap with a pointer to the rest (A15)"
      - "inlineDiff fences a diff up to the inline cap, and a larger one becomes 'Too large to inline' with its fenced --stat (A15)"
      - "unitDiff of a spec step is the inline diff from its first commit's parent to its last commit, and '' for a step with no commits (A15)"
      - "unitDiff of a quality batch B2 is diffOf the second batch, and B0, B9 and Bx give '' (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/review_diffs_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for ReviewDiffs"
---
# 07-02 · ReviewDiffs

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What diff each reviewer and skeptic sees is pinned on ReviewDiffs, which has no test today (A15).

## Do

- `review_diffs_test.dart`: ReviewDiffs (`lib/src/chain/presentation/review/review_diffs.dart`,
  constructor :14) from a `RunUnit`'s `ctx`, `store`; `git` a MockGitRepositoryInterface whose
  `out` is stubbed per argument list (mocktail compares lists deeply; capture the list to assert
  the `:(exclude,glob)` entries); `committer` a MockCommitter (unused).
- The caps and texts come from `review_diffs.dart`; build diffs of the needed length with
  `'+x\n' * n`.
- Commits for `unitDiff` come from `u.commit(…)` (two of step 01-01: `inlineDiff('<first>^',
  '<last>')`).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/review/review_pipeline_test.dart` "the quality review has the chain diff inlined" → cases 1, 2 (and 08-04)
- `test/e2e/review/review_pipeline_test.dart` "the spec review runs once per step with its diff inlined, skipping characterize steps" → case 3 (and 08-04)
- `test/e2e/review/skeptic_test.dart` "one skeptic per reviewer run a spec review of two steps, 3 findings and 0, launches one skeptic that gets all three ids and that step's diff" → case 4 (and 07-03)
- `test/e2e/review/skeptic_test.dart` "one skeptic per reviewer run a quality review of two batches launches a skeptic per batch" → cases 1, 5 (and 07-03)
