---
id: 02-01
title: "Test snapshots and human-only failures"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D16, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/human_only_failures.dart
  - tool/agentctl/lib/src/gates/presentation/test_snapshots.dart
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace_gate_test.dart test/check_gate_test.dart test/quick_gate_test.dart test/chain/presentation/gates/chain_gate_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): test snapshots and human-only failures into gates"
---
# 02-01 · Test snapshots and human-only failures

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]].

## Goal

The two helpers the check, quick and chain gates share leave `orchestrator_gates.dart` for the `gates` area (A1).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.67.0` → `0.68.0` (this chain's only bump).
- `lib/src/gates/domain/human_only_failures.dart`: `humanOnlyFailures`, moved unchanged, plus its own `const _agentctlDir = 'tool/agentctl';` (it reads it; `orchestrator_gates.dart` keeps its copy). Pure; it imports nothing of `presentation/` or `data/`.
- `lib/src/gates/presentation/test_snapshots.dart`: `snapshotAt` and `_now`, the latter renamed `snapshotNow` (body unchanged).
- `lib/src/commands/orchestrator_gates.dart`: delete the moved declarations and import the two new files; its `_now(` calls become `snapshotNow(`.
- Repoint `lib/src/chain/presentation/gates/chain_gate.dart`'s `show humanOnlyFailures` import to `gates/domain/human_only_failures.dart` (an import-only edit), and every test that imports these names.

## Don't

- Don't move anything else out of `orchestrator_gates.dart` here.
- Don't let `human_only_failures.dart` import a `presentation/` or `data/` file.
