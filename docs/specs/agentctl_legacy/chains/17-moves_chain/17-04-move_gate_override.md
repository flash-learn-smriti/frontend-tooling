---
id: 17-04
title: "gate_override into chain/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/gate_override.dart
  - tool/agentctl/lib/src/orchestrator/gate_override.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/domain/gate_override_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/gate_override\.dart''']
commit: "refactor(agentctl): gate_override into chain/domain"
---
# 17-04 · gate_override into chain/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/gate_override.dart` moves to `lib/src/chain/domain/gate_override.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/gate_override.dart lib/src/chain/domain/gate_override.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/orchestrator/gate_override_test.dart test/chain/domain/gate_override_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
