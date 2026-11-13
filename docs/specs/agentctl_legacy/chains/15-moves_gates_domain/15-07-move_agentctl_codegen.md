---
id: 15-07
title: "agentctl_codegen into gates/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/agentctl_codegen.dart
  - tool/agentctl/lib/src/orchestrator/agentctl_codegen.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/domain/agentctl_codegen_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/agentctl_codegen\.dart''']
commit: "refactor(agentctl): agentctl_codegen into gates/domain"
---
# 15-07 · agentctl_codegen into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/agentctl_codegen.dart` moves to `lib/src/gates/domain/agentctl_codegen.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/agentctl_codegen.dart lib/src/gates/domain/agentctl_codegen.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/agentctl_codegen_test.dart test/gates/domain/agentctl_codegen_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
