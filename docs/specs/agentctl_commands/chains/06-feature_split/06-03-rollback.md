---
id: 06-03
title: "Rollback"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/rollback.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/restack_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): rollback into feature/presentation"
---
# 06-03 · Rollback

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`rollback` lives in `feature/presentation/rollback.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/feature/presentation/rollback.dart`: `rollback`, body unchanged.
- `lib/src/orchestrator/feature.dart`: delete it and any import only it used.
- Repoint `lib/agentctl.dart` and `test/restack_test.dart` (`show rollback`) — import-only.

## Don't

- Don't change a git command, its order, or what is force-pushed or reverted.
