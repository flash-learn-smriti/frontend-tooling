---
id: 11-01
title: "Preflight: guards"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.10
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart
    cases:
      - "a plan with a plan-check issue throws 'plan-check failed:' listing the issue indented, before any git call (A17)"
      - "a chain whose steps are all runner: human throws 'chain 01 is run by hand — follow its step files' before any git or GitHub call (A17)"
      - "on a branch other than the feature branch, the chain branch or a clean lower chain branch, preflight throws 'run the chain from the feature worktree' (A17)"
      - "on feat-topic--01 with a clean tree, chain 02's preflight goes on and switches to feat-topic--02 (A17)"
      - "uncommitted changes with no current.json of this chain throw 'uncommitted changes and no interrupted phase to resume' listing them (A17)"
      - "uncommitted changes with this chain's current.json go on and log the next unit as resuming its role and session (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/preflight_guards_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): Preflight unit setup; unit tests for its guards"
---
# 11-01 · Preflight: guards

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/preflight_unit|Preflight unit setup]] ·
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The shared Preflight setup exists, and what stops a run before it touches anything is pinned
(A17).

## Do

- Create `test/support/preflight_unit.dart` with `PreflightUnit` and `happy()` exactly as the
  Preflight unit setup note says; add the mocks it needs to `mocks.dart`.
- `test/chain/presentation/run/preflight_guards_test.dart` (beside the files of 11-02 to 11-06): each case builds a
  `PreflightUnit`, calls `happy()`, overrides the one stub it breaks, and calls
  `preflight.preflight()`.
- The plan-check case seeds a step file with an unknown `tdd:`; the human case seeds steps with
  `runner: human` (`stepFile(id:, extra: 'runner: human\n')`); "before any git call" is
  `verifyNever(() => git.branch())` and no `FakeGitHub.calls`.
- The resume case saves `InProgress` for `01-01/green` (role implementer, a session) to
  `u.paths.inProgress` and expects `u.log` to hold `next: 01-01/green (resuming implementer,
  session <s>)` (read the exact text in `preflight.dart`).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/run/preflight_test.dart` unless named:

- "a format 3 plan whose chain 01 bumped the pubspec preflight refuses a version that is not one step from the merge-base (A13, A16)" → case 1 (and `test/plan/presentation/plan_check_test.dart` "reports a version that is not one step from the merge-base (A13, A16)")
- "a format 3 plan whose chain 01 bumped the pubspec preflight accepts chain 01's version after chain 01 bumped the pubspec on the feature branch (A16)" → `test/plan/presentation/plan_check_test.dart` "accepts chain 01's version after chain 01 bumped the pubspec on the feature branch (A16)"
- "run-chain refuses a human chain before any branch, PR or commit (A7)" → case 2
- "stacked chains chain 02 preflight starts while the worktree is on chain 01's branch (A15)" → case 4
- "uncommitted changes without an interrupted phase stop preflight" → case 5
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures a re-run after the outage finishes the chain unchanged" → case 6 (and 09-07)
- case 3 pins the branch guard every end-to-end run passed.
