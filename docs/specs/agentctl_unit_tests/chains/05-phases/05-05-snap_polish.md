---
id: 05-05
title: "SnapPhase and PolishPhase"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/phases/snap_phase_test.dart
    cases:
      - "appliesTo is true only for a step with goldens:, isDone once a snap commit exists, and the order is 30 (A13)"
      - "a passing snap marks the gate phase 01-01/snap, runs the snap gate and commits 'test(demo): 01-01 goldens' with phase snap (A13)"
      - "a failing snap throws a non-overridable Halt at '01-01 snap' carrying the summary and commits nothing (A13)"
  - file: tool/agentctl/test/chain/presentation/phases/polish_phase_test.dart
    cases:
      - "a passing 'polish topic 01-01 --then-verify' commits 'style(demo): 01-01 polish' with no rung and no climb (A13)"
      - "a failing first polish gate climbs the lint-fixer with the --verify gate and the failure as prior, and commits with that rung (A13)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases/snap_phase_test.dart test/chain/presentation/phases/polish_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the snap and polish phases"
---
# 05-05 · SnapPhase and PolishPhase

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The two gate-only phases are pinned over a mocked gate runner and committer (A13).

## Do

- `snap_phase_test.dart`: SnapPhase (`lib/src/chain/presentation/phases/snap_phase.dart`,
  constructor :21) from a `RunUnit`'s `ctx`, `store`, `ws`; `support` a MockRunSupport
  (`markGatePhase`), `committer` a MockCommitter, `gateRunner` a MockGateRunner (`runGate`
  returns a passing or failing GateOutcome). A step with goldens is `stepFile(id: '01-01',
  extra: 'goldens: [packages/demo/test/goldens/a_golden_test.dart]\n')`.
- `polish_phase_test.dart`: PolishPhase (`lib/src/chain/presentation/phases/polish_phase.dart`,
  constructor :26) with `paths` from the `RunUnit`, `ladder` a MockLadder, and the same mocks;
  no in-progress record exists.
- Verify the gate argument lists the mocks received (`['snap', 'topic', '01-01']`, `['polish',
  'topic', '01-01', '--then-verify']`, then `--verify` for the lint-fixer's gate).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/phases/snap_phase_test.dart` "a step that declares goldens gets a snap commit between green and polish" → snap cases 1, 2 (and 05-01; the bench run: 06-03)
- `test/e2e/phases/phase_registration_test.dart` "a strict step with goldens runs the red, green, snap, polish and check gates in that order (A5)", "a strict step without goldens runs no snap gate (A5)" → snap case 1
- `test/e2e/phases/polish_phase_test.dart` "polish a clean step runs one polish gate invocation, which verifies" → polish case 1
- `test/e2e/phases/polish_phase_test.dart` "polish a step with diagnostics gets the lint-fixer, then the separate --verify" → polish case 2
- snap case 3 pins the snap halt the end-to-end golden case relied on.
