---
id: 18-06
title: "stack into feature/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/feature/domain/stack.dart
  - tool/agentctl/lib/src/orchestrator/stack.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/feature/domain/stack_test.dart test/feature_run_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/stack\.dart''']
commit: "refactor(agentctl): stack into feature/domain"
---
# 18-06 · stack into feature/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/stack.dart` moves to `lib/src/feature/domain/stack.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/stack.dart lib/src/feature/domain/stack.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/stack_test.dart test/feature/domain/stack_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
