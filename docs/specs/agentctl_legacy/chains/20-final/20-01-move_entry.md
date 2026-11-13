---
id: 20-01
title: "The run-chain composition into core/di"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.20
decisions: [D7, D15]
read: []
files:
  - tool/agentctl/lib/src/core/di/chain_run_root.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/import_order_test.dart test/workspace/domain/lock_test.dart test/self_hosting_paths_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the run-chain composition into core/di"
---
# 20-01 · The run-chain composition into core/di

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The run-chain composition lives in the composition root, and `lib/src/orchestrator/` is empty (D7).

## Do

- `git mv lib/src/orchestrator/entry.dart lib/src/core/di/chain_run_root.dart`, body unchanged.
- `run_chain_command.dart`, `feature_run_command.dart` and the tests (`test/workflow_git_test.dart`, `test/workspace/domain/lock_test.dart`, `test/self_hosting_paths_test.dart`) import the new path, imports only.
- `test/import_order_test.dart` names `lib/src/core/di/chain_run_root.dart` where it named `entry.dart`.

## Don't

- Don't touch the construction rule's exemption (20-02).
