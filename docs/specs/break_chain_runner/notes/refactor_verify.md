---
tags:
  - spec-note
topic: break_chain_runner
kind: rule
---
# Refactor verify

What a `tdd: refactor` step's `verify:` runs here, given what the gates run. Adapted from
[[specs/agentctl_filesys/notes/refactor_verify|agentctl_filesys]].

## Facts

- Green runs no tests in refactor mode. Check runs the test files the step changed (every
  slice it moved and the shrinking `run_chain_test.dart`) plus every test file that imports a
  changed `lib/` file directly, and halts on a lost case name or a lower assertion total (A1).
- A moved slice reaches `ChainRun` through `test/support/chain_run_harness.dart`, which
  `testsToRun` does not follow (its `ponytail:`), so a later step's check may skip it. The
  chain gate runs the whole agentctl suite under self hosting and catches it there.
- So `verify:` is `dart analyze --fatal-infos`, `test/structure_test.dart` (63 lines: line
  cap, placement, imports) and the slice files the step moves. `test/run_chain_test.dart`
  (about 13 minutes at the start) is never in `verify:`; `step_gate_minutes` is 40.
- No codegen in `verify:`: the implementer runs `dart run tool/agentctl/bin/gen.dart
  tool/agentctl` from the repo root before its self-check when it added or changed an
  annotation, and commits the output.

## Decisions

D17, D20
