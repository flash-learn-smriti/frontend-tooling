---
id: 01-26
title: "refactor verdict in check"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D19, D20, D21]
read: ["tool/agentctl/lib/src/commands/orchestrator_gates.dart", "tool/agentctl/lib/src/orchestrator/run_chain.dart"]
files:
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
tests:
  - file: tool/agentctl/test/check_gate_test.dart
    cases:
      - "check on a refactor step passes when every case moved intact (A25)"
      - "check on a refactor step reports a renamed case under lost_cases (A25)"
      - "check on a refactor step reports an emptied test body under weakened_tests (A29)"
      - "lost_cases and weakened_tests halt the run as human-only (A25, A26, A29)"
      - "check on a refactor step reports a failing selected case under failing_cases (A27)"
      - "check on a refactor step does not run an unrelated test file (A27)"
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/check_gate_test.dart"]
forbid: []
commit: "feat(agentctl): check judges refactor steps"
---
# 01-26 · refactor verdict in check

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]].

## Goal

Check carries the [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]] guarantee.

## Do

- `check`: for `refactor`, compare `snapshotAt(base)` with the disk: `lostCases` → `lost_cases`, a lower `assertionTotal` → `weakened_tests`; run `testsToRun` over the step's changes since `base` → `failing_cases`.
- `run_chain.dart`: `_humanOnlyCheck` gains `lost_cases` and `weakened_tests`; the fixer brief gains a `failing_cases` line ("make the code pass them; never change an assertion").

## Don't

- Don't halt on `failing_cases` (D21).
