---
id: 06-06
title: "Feature start; feature.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/feature_start.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/lifecycle_test.dart test/workflow_git_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): feature-start into feature/presentation; feature.dart deleted"
---
# 06-06 · Feature start; feature.dart deleted

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`featureStart` and `moveSpec` live in `feature/presentation/feature_start.dart` and `lib/src/orchestrator/feature.dart` no longer exists (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/feature/presentation/feature_start.dart`: `featureStart`, `moveSpec`, bodies unchanged (its `Platform.environment['PATH']` read stays: D2).
- Delete `lib/src/orchestrator/feature.dart`.
- Repoint `lib/agentctl.dart`, `test/lifecycle_test.dart` (`featureStart`) and `test/workflow_git_test.dart` (`moveSpec`) — import-only; `grep -rn "orchestrator/feature.dart" tool/agentctl/lib tool/agentctl/test` finds nothing.

## Don't

- Don't change the worktree, branch, commit or codegen steps of `featureStart`, or their order.
