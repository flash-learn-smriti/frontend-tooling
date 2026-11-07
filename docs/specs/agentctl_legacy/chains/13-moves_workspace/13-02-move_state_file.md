---
id: 13-02
title: "state_file into workspace/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/state_file.dart
  - tool/agentctl/lib/src/orchestrator/state_file.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/domain/state_file_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/state_file\.dart''']
commit: "refactor(agentctl): state_file into workspace/domain"
---
# 13-02 · state_file into workspace/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/state_file.dart` moves to `lib/src/workspace/domain/state_file.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/state_file.dart lib/src/workspace/domain/state_file.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/state_file_test.dart test/workspace/domain/state_file_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
