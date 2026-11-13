---
id: 08-04
title: "ReviewPipeline: conducting a review"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/review_pipeline_conduct_test.dart
    cases:
      - "the spec review launches spec-reviewer review/spec/<id> only for steps with commits in this chain, skips characterize steps, marks every step reviewed and the book complete (A15)"
      - "a spec-reviewer brief carries the step file's text, the step's inline diff and the later steps' ids and paths (A15)"
      - "a saved state with 01-01 reviewed launches only review/spec/01-02, and save gets the state after each step (A15)"
      - "the quality review launches quality-reviewer review/quality/B<n> per batch, each brief with that batch's diff, skipping reviewed batches (A15)"
      - "findings are added as S<n> with the step as source, or Q<n> with the batch as source (A15)"
      - "runReview with a saved complete state launches no reviewer and goes on to the skeptic (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/review_pipeline_conduct_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for how a review is conducted"
---
# 08-04 · ReviewPipeline: conducting

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

Which reviewer launches a review makes, with which brief, and how it resumes, is pinned on
`ReviewPipeline.conductReview` (A15).

## Do

- New file beside 08-03's, same construction; `agents.runFixed` returns reviewer outcomes with
  `findings` (two for 01-01, none for 01-02) and `diffs.inlineDiff`/`qualityBatches`/`diffOf`
  return labelled strings.
- Seed both step files (`u.seed(…)`; a third, characterize step for case 1) and `u.commit(…)` for
  the steps that have commits in this chain.
- Call `conductReview(stage, ReviewBook(state), save)` directly for cases 1–5 and `runReview`
  for case 6 (with `MockSkeptic.challengeFindings` verified).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/review/review_pipeline_test.dart` "the spec review runs once per step with its diff inlined, skipping characterize steps" → cases 1, 2 (and 07-01, 07-02)
- `test/e2e/review/review_pipeline_test.dart` "the spec review resumes at the step whose review halted" → case 3 (and 07-01, 08-03)
- `test/e2e/review/review_pipeline_test.dart` "the quality review has the chain diff inlined" → case 4 (and 07-02)
- `test/e2e/review/skeptic_test.dart` "one skeptic per reviewer run a spec review of two steps, 3 findings and 0, launches one skeptic that gets all three ids and that step's diff", "… a quality review of two batches launches a skeptic per batch" → case 5 (and 07-03)
- `test/e2e/agents/budget_guard_test.dart` "the token budget keeps a finished review when it halts before the skeptic" → case 6
