---
id: 12-06
title: "roles into agents/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/roles.dart
  - tool/agentctl/lib/src/orchestrator/roles.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agents/domain/roles_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/roles\.dart''']
commit: "refactor(agentctl): roles into agents/domain"
---
# 12-06 · roles into agents/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/roles.dart` moves to `lib/src/agents/domain/roles.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/roles.dart lib/src/agents/domain/roles.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/orchestrator/roles_test.dart test/agents/domain/roles_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
