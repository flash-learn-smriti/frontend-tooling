---
id: 12-03
title: "Smoke: happy path, halt and resume, review fix"
packages: [tool/agentctl]
tdd: characterize
decisions: [D8, D26]
read: []
files: []
tests:
  - file: tool/agentctl/test/e2e/happy_path_test.dart
    cases:
      - "a strict step with goldens commits red, green, snap, polish and done, passes the chain gate and both reviews, and the wrap-up marks the PR ready (A19)"
  - file: tool/agentctl/test/e2e/halt_and_resume_test.dart
    cases:
      - "a spent ladder halts with a report and agent:halted, and after a human fix commit the re-run gates first and finishes the chain (A20)"
  - file: tool/agentctl/test/e2e/review_fix_test.dart
    cases:
      - "a confirmed review finding is posted, fixed by one fixer run in a review-fix commit, the chain gate runs again, and the PR is ready (A21)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/e2e/happy_path_test.dart test/e2e/halt_and_resume_test.dart test/e2e/review_fix_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): smoke flows for the happy path, a halt and resume, and a review fix"
---
# 12-03 · Smoke: three flows

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]].

## Goal

Three whole-chain flows stay pinned end to end, one file each so they run in parallel (A19–A21).

## Do

- Each file uses `test/support/chain_run_harness.dart` exactly as the moved files under
  `test/e2e/` do: `chainFixture()`, a temp `StatePaths`, `chainRun(…)` with FakeRunner
  (`defaultAgent` plus the role answers the flow needs), FakeGates, FakeGitHub; dispose in
  `tearDown`. One case per file.
- Happy path: the fixture's step 01-01 with `goldens:` (as
  `test/e2e/phases/snap_phase_test.dart` sets it up), all gates passing, reviewers with no
  findings; assert the commit phases of 01-01 in order with `chainCommits(f)`, the
  `chain-gate`, `review` (spec, quality) and `wrapup` commits, exit 0 and the PR's ready label.
  Take the flow from `test/e2e/run/committer_test.dart` "a clean run commits every phase
  boundary with trailers".
- Halt and resume: FakeGates failing `green` on every rung; the first run returns 1 with
  `agent:halted` and a halt comment; then a human commit (`Agent-Phase: human`, step 01-01)
  fixing it, `green` passing, and a second run finishing with exit 0 whose first gate call is
  `green` before any agent launch. Take it from `test/e2e/phases/green_phase_test.dart` "a human
  fix after a halt re-runs that phase gate first".
- Review fix: a quality reviewer reporting one finding the skeptic does not refute; assert one
  fixer launch, a `review-fix` commit for the finding, a second chain-gate run, exit 0. Take it
  from `test/e2e/review/finding_fixer_test.dart` "confirmed review findings are posted and fixed
  by one fixer run".
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file or `chain_run_harness.dart`; a case that fails is a finding.
- Don't add a second case to any of these files: the layer allows five in all (A24).
