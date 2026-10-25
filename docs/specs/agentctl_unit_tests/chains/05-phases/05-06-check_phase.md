---
id: 05-06
title: "CheckPhase"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
    cases:
      - "a check with missing cases climbs the fixer on 01-01/check with the gate as prior, commits 'fix(demo): 01-01 check' with phase check-fix and the rung, then the done commit (A13)"
      - "outside_packages, undeclared_images, lost_cases, weakened_tests and pubspec_edits each throw a non-overridable Halt at '01-01 check' with no climb and no commit (A13)"
      - "a check that reports only a forbid match climbs the fixer (A13)"
      - "a passing check commits the step's commit subject with body 'Step 01-01: Step 01-01' and phase done, with no climb, then syncs GitHub as running (A13)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases/check_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the check phase"
---
# 05-06 · CheckPhase

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

Which check failures go to the fixer and which halt for a human is pinned on CheckPhase (A13).

## Do

- `check_phase_test.dart`: CheckPhase (`lib/src/chain/presentation/phases/check_phase.dart`,
  constructor :29) from a `RunUnit`'s `ctx`, `store`, `ws`, `paths`; `ladder` a MockLadder,
  `gateRunner` a MockGateRunner, `committer` a MockCommitter, `support` a MockRunSupport,
  `reporter` a MockGitHubReporter (`syncGitHub`).
- A failing check is a GateOutcome whose data carries the key under test (`missing_cases`,
  `forbidden`, `outside_packages`, `undeclared_images`, `lost_cases`, `weakened_tests`,
  `pubspec_edits`; the human-only keys are `_humanOnlyCheck` in `check_phase.dart`). The halting
  case loops over the five keys with a fresh phase each.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/phases/check_phase_test.dart`:

- "a red check gets the fixer and a check-fix commit" → case 1
- "a check failure outside the step halts without an agent", "lost_cases halts the run without an agent (A25, A26, A29)", "weakened_tests halts the run without an agent (A25, A26, A29)", "a check that reports pubspec_edits halts the step without a fixer (A9)" → case 2
- "a check that reports only a forbid match still goes to the fixer" → case 3
- case 4 pins the done commit the end-to-end runs made on every step.
