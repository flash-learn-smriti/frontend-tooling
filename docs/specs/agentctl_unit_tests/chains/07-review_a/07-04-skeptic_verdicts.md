---
id: 07-04
title: "Skeptic: verdicts"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/skeptic_verdicts_test.dart
    cases:
      - "each verdict sets refuted, the skeptic's reasoning and challenged on its finding and records a verdict row in finding order (A15)"
      - "a finding left without a verdict gets one retry launch carrying only its id, and that verdict is applied (A15)"
      - "a finding still without a verdict after the retry is confirmed with reasoning 'no verdict returned' (A15)"
      - "a verdict for an id outside the launched group is logged as ignored and records no row (A15)"
      - "save gets the book after each launch, so the first group's verdicts are saved when the second launch throws (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/skeptic_verdicts_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for how the skeptic's verdicts are applied"
---
# 07-04 · Skeptic: verdicts

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a skeptic's verdicts land on the findings and the ledger, and what happens to a missing one,
is pinned on Skeptic (A15).

## Do

- New file beside 07-03's, same construction; `runFixed` returns a queue of outcomes whose
  structured result is `{'verdicts': [{'id':, 'refuted':, 'reasoning':}]}` (see
  `test/support/chain_run_harness.dart` `verdicts(…)` for the shape).
- The retry launch's key is `<key>-retry`; assert the ids in its brief.
- Verdict rows come from `u.ledger`; the ignored-verdict line from `u.log`.
- The throwing case stubs the second `runFixed` with `thenThrow(StateError('x'))` and checks the
  last saved state before the throw.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/review/skeptic_test.dart`:

- "one skeptic per reviewer run records one verdict per finding in the ledger" → case 1
- "one skeptic per reviewer run a finding without a verdict gets one more skeptic" → case 2
- "one skeptic per reviewer run a finding still without a verdict is confirmed, not dropped" → case 3 (and 08-03)
- "one skeptic per reviewer run a verdict for an id outside the group is ignored" → case 4
- "one skeptic per reviewer run a halt between groups resumes at the next unchallenged group" → case 5 (and 07-03)
