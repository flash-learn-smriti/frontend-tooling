---
id: 17-03
title: "paths into chain/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/state_paths.dart
  - tool/agentctl/lib/src/orchestrator/paths.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/self_hosting_paths_test.dart test/workspace/domain/lock_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/paths\.dart''']
commit: "refactor(agentctl): paths into chain/domain"
---
# 17-03 · paths into chain/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/paths.dart` moves to `lib/src/chain/domain/state_paths.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/paths.dart lib/src/chain/domain/state_paths.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).
- Regenerate: the container names the old path.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
