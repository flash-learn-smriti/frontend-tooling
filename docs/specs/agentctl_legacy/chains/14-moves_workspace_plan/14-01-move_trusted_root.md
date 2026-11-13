---
id: 14-01
title: "trusted_root into workspace/domain"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.14
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/trusted_root.dart
  - tool/agentctl/lib/src/orchestrator/trusted_root.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/domain/trusted_root_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/trusted_root\.dart''']
commit: "refactor(agentctl): trusted_root into workspace/domain"
---
# 14-01 · trusted_root into workspace/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/trusted_root.dart` moves to `lib/src/workspace/domain/trusted_root.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/trusted_root.dart lib/src/workspace/domain/trusted_root.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/trusted_root_test.dart test/workspace/domain/trusted_root_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
