---
id: 17-05
title: "halt_memory into chain/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/halt_memory.dart
  - tool/agentctl/lib/src/orchestrator/halt_memory.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/domain/halt_memory_test.dart test/chain/domain/halt_record_test.dart test/chain/domain/halt_memory_tree_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/halt_memory\.dart''']
commit: "refactor(agentctl): halt_memory into chain/domain"
---
# 17-05 · halt_memory into chain/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/halt_memory.dart` moves to `lib/src/chain/domain/halt_memory.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/halt_memory.dart lib/src/chain/domain/halt_memory.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/orchestrator/halt_memory_test.dart test/chain/domain/halt_memory_test.dart`; `git mv test/orchestrator/halt_record_test.dart test/chain/domain/halt_record_test.dart`; `git mv test/halt_memory_tree_test.dart test/chain/domain/halt_memory_tree_test.dart`.
- `git mv` its `.freezed.dart` twin alongside, then regenerate.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
