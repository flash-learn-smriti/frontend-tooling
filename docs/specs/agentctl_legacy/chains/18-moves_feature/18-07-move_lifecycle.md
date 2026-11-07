---
id: 18-07
title: "lifecycle into feature/presentation"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/lifecycle.dart
  - tool/agentctl/lib/src/orchestrator/lifecycle.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/feature/presentation/lifecycle_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/lifecycle\.dart''']
commit: "refactor(agentctl): lifecycle into feature/presentation"
---
# 18-07 · lifecycle into feature/presentation

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/lifecycle.dart` moves to `lib/src/feature/presentation/lifecycle.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/lifecycle.dart lib/src/feature/presentation/lifecycle.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/lifecycle_test.dart test/feature/presentation/lifecycle_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
