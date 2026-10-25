---
id: 05-03
title: "RedPhase"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/phases/red_phase_test.dart
    cases:
      - "a strict step climbs 01-01/red as test-writer with the red gate and the step's packages, then commits 'test(demo): 01-01 pin step 01-01' with phase red and the rung (A13)"
      - "the strict red brief asks for tdd-stub stubs and names the red self-check (A13)"
      - "the characterize red brief calls a failing case a finding and names no red self-check (A13)"
      - "strict and characterize red briefs say dependencies and versions are the plan's and name test_dispute, with no pubspec bullet or version bump (A13)"
      - "the characterize haltIf is a Halt at 01-01/red with the gate's summary and the failing case for a non-empty characterize_failing, and null for an empty one (A13)"
      - "appliesTo is true for strict and characterize and false for refactor and none; isDone once a red commit of the step is in the chain (A13)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases/red_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the red phase"
---
# 05-03 · RedPhase

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What the red phase asks of the test-writer, and when it halts a characterize step, is pinned on
RedPhase over a mocked ladder (A13).

## Do

- `red_phase_test.dart`: RedPhase (`lib/src/chain/presentation/phases/red_phase.dart`,
  constructor :22) from a `RunUnit`'s `ctx`, `store`, `ws`; `ladder` a MockLadder (`climb`
  returns `LadderResult(rung: 2)`), `committer` a MockCommitter.
- Seed the step file and package (`u.seed(…)`); a characterize step is
  `stepFile(id: '01-01', tdd: 'characterize', stubs: '')` given as `seed`'s text and parsed into
  the plan.
- Capture climb's `brief:` and `haltIf:` closures and call them: `brief(1, [], null)` for the
  text; `haltIf(<GateOutcome with data characterize_failing: ['answers 42']>)` for the halt.
- Every case passes on today's code; the brief phrases to assert are in the end-to-end cases under
  **Replaces** and in `red_phase.dart`.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't assert whole briefs; assert the phrases the cases name.

## Replaces

From `test/e2e/phases/red_phase_test.dart` unless named:

- "a characterize step goes from red to polish without launching an implementer (A47)" → cases 1, 3 (and 05-04)
- "a characterize step the test-writer's red brief asks for no pubspec change or version bump (A19)" → case 4
- "a characterize step the test-writer's red brief says the workflow applied deps: and version: and names test_dispute (A19)" → case 4
- "a characterize step a failing characterize case halts the chain with its output and no implementer (A48)" → case 5 (and 04-04)
- "a characterize step a resumed characterize step after red does not launch the implementer (A47)" → case 6 (and 05-01, 05-04)
- `test/e2e/phases/step_pipeline_test.dart` "a refactor step a refactor step skips red and runs green, polish and check (A24)", "a refactor step (guard) a strict step still runs red first (A28)" → case 6
- case 2 pins the strict brief the end-to-end runs used without asserting.
