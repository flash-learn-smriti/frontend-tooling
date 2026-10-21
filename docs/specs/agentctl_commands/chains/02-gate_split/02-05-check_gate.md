---
id: 02-05
title: "The check gate; orchestrator_gates.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/check_gate.dart
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/check_gate_test.dart test/chain/presentation/chain_run_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the check gate into gates; orchestrator_gates.dart deleted"
---
# 02-05 · The check gate; orchestrator_gates.dart deleted

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]].

## Goal

`check` lives in `gates/presentation/check_gate.dart` and `lib/src/commands/orchestrator_gates.dart` no longer exists (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/gates/presentation/check_gate.dart`: `alwaysAllowed`, `check`, `_agentctlDir`, `_agentctlSource`, `_addedIn`, `_handWritten`, `_missingCases`, and whatever helper the import-only prerequisite added for `check` ([[specs/agentctl_commands/notes/import_only_edits|import-only edits]]), bodies unchanged; it imports `refactor_verdict.dart` and `test_snapshots.dart`.
- Delete `lib/src/commands/orchestrator_gates.dart`; nothing is left in it.
- Repoint every importer: `lib/agentctl.dart` (`check`), `test/support/chain_run_harness.dart`, `test/check_gate_test.dart` and any other test importing the deleted file (import-only edits).
- No `import` or `export` of `orchestrator_gates.dart` is left in `tool/agentctl/lib` or `tool/agentctl/test` (a comment that names it elsewhere stays: editing it is not import-only).

## Don't

- Don't change `check`'s result keys (`missing_cases`, `outside_packages`, `outside_files`, `forbidden`, `undeclared_images`, `test_drift`, `lost_cases`, `weakened_tests`, `failing_cases`).
- Don't touch `lib/agentctl.dart` beyond its imports.
