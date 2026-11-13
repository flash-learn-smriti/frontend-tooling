---
id: 06-06
title: "The green gate and the gate fingerprint"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D22]
read: []
files: []
tests:
  - file: tool/agentctl/test/commands/green_test.dart
    cases:
      - "the green gate of a strict step ignores test changes since red outside its packages, such as a merge from dev (A17)"
      - "(guard) the green gate of a strict step reports a test change since red inside its packages in test_edits (A17)"
      - "the green gate of a refactor step accepts test edits (A24)"
  - file: tool/agentctl/test/orchestrator/gate_fingerprint_test.dart
    cases:
      - "a verdict that differs only in what was cached is the same failure (A14)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/commands/green_test.dart test/orchestrator/gate_fingerprint_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): the green gate and the fingerprint outside the chain-run files"
---
# 06-06 · The green gate and the fingerprint

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

Four cases that sat in chain-run files without running a chain get a home of their own (A14, A17).

## Do

- `test/commands/green_test.dart`: `green()` (`lib/src/commands/green.dart`) over
  `StepContext.load(ws, 'topic', '01-01', git: <a MockGitRepositoryInterface>)` on a memory
  workspace (`Workspace('/w', RecordingShell(), files: MemoryFileStore())` seeded with
  `docs/specs/topic/requirements.md`, `plan.md` (`plan2` from `test/_fixture.dart`), the step
  file and `packages/demo/pubspec.yaml`). Stub `findTrailerCommit` → the red sha and
  `changesSince` → the changes the case needs (`packages/other/test/x_test.dart` for case 1,
  `packages/demo/test/answer_01_01_test.dart` for case 2); the step's `verify:` is `["true"]` and
  its tests' runs are answered by the shell.
- Case 3 seeds a `tdd: refactor` step with an edited test file and expects no `test_edits` problem.
- New `test/orchestrator/gate_fingerprint_test.dart` (not `orchestrator_units_test.dart`, too long
  to inline): two `GateOutcome(1, json, '')` whose json differ only in `cached` /
  `packages_cached` have the same `fingerprint`, as that file's group `gate failure
  fingerprint` builds them.
- Every case passes on today's code; copy the setups from the cases under **Replaces**.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/chain_run_test.dart` "the green gate of a strict step ignores test changes outside its packages, such as a merge from dev" → case 1
- `test/e2e/chain_run_test.dart` "the green gate of a strict step (guard) still freezes the tests of its own packages" → case 2
- `test/e2e/phases/step_pipeline_test.dart` "a refactor step the green gate of a refactor step accepts test edits (A24)" → case 3
- `test/e2e/gates/chain_gate_test.dart` "the chain gate and its cache a verdict that differs only in what was cached is the same failure" → case 4
