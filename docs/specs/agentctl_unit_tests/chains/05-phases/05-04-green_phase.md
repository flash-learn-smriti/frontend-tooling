---
id: 05-04
title: "GreenPhase"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/phases/green_phase_test.dart
    cases:
      - "a passing arbitrated climb of 01-01/green commits 'feat(demo): 01-01 green' with phase green and the rung (A13)"
      - "a test_wrong ruling climbs 01-01/green/red-fix as test-writer with red --fix, commits 'test(demo): 01-01 correct a pinned test' staging only test files, records the ruling and the dispute, then climbs green again (A13)"
      - "an implementer_wrong ruling climbs again from the disputed rung with the ruling in the brief, and only the first climb gets gateFirst (A13)"
      - "with disputes_per_step 2 the third dispute throws 'test dispute 3 in one step' after two arbitrations, and with 1 the second does (A13)"
      - "appliesTo is false only for a characterize step; isDone once a green commit of the step exists (A13)"
      - "the refactor green brief allows moving and splitting tests and forbids changing an assertion (A13)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases/green_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the green phase and its disputes"
---
# 05-04 · GreenPhase

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The green phase's commit, its test-dispute loop and its budget of disputes are pinned on
GreenPhase over a mocked ladder and arbiter (A13).

## Do

- `green_phase_test.dart`: GreenPhase (`lib/src/chain/presentation/phases/green_phase.dart`,
  constructor :30) from a `RunUnit`'s `ctx`, `store`, `ws`, `ledger`; `repo` a MockRepo,
  `github` a FakeGitHub, `ladder` a MockLadder, `arbiter` a `MockArbiter`, `committer` a
  MockCommitter, `reporter` a MockGitHubReporter, `records` a real `RunRecords(ctx:, store:,
  ws: u.ws, paths: u.paths)`.
- A dispute is a `LadderResult` carrying the implementer's `test_dispute`; the ruling is the
  `arbitrate` stub's return (`{'verdict': 'test_wrong', …}`). Stub `climb` with a queue of results.
- Read the disputes file back with `records.disputes()` and the ruling row from `u.ledger`.
- The refactor case seeds a `tdd: refactor` step and calls the captured `brief`.
- Every case passes on today's code; setups and texts come from the cases under **Replaces**.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/phases/green_phase_test.dart` unless named:

- "a test dispute ruled test_wrong commits a red-fix, then green" → case 2 (and smoke `test/e2e/test_dispute_test.dart`)
- "test disputes a second dispute in a step continues, a third halts", "test disputes disputes_per_step: 1 halts on the second dispute" → case 4
- "a human fix after a halt re-runs that phase gate first" → case 3 (and 04-03)
- `test/e2e/phases/red_phase_test.dart` "a characterize step goes from red to polish without launching an implementer (A47)", "a characterize step a resumed characterize step after red does not launch the implementer (A47)" → case 5
- `test/e2e/phases/step_pipeline_test.dart` "a refactor step the refactor green brief allows moving and splitting tests and forbids changing assertions (A24)" → case 6
- case 1 pins the green commit the end-to-end runs made on every step.
