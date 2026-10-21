---
id: 06-05
title: "Feature finish"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/feature_finish.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/feature_finish_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): feature-finish into feature/presentation"
---
# 06-05 · Feature finish

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`featureFinish` and `saveRunRecords` live in `feature/presentation/feature_finish.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/feature/presentation/feature_finish.dart`: `featureFinish`, `saveRunRecords`, bodies unchanged.
- `lib/src/orchestrator/feature.dart`: delete them and any import only they used (its allowlist entry went in 06-04).
- Repoint `lib/agentctl.dart` and `test/feature_finish_test.dart` — import-only.

## Don't

- Don't change which issues, branches, worktrees or state directories are removed, or their order.
