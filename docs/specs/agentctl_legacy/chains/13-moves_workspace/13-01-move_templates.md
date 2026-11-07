---
id: 13-01
title: "templates into workspace/domain"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.13
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/templates.dart
  - tool/agentctl/lib/src/orchestrator/templates.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/publish_plan_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/templates\.dart''']
commit: "refactor(agentctl): templates into workspace/domain"
---
# 13-01 · templates into workspace/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/templates.dart` moves to `lib/src/workspace/domain/templates.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/templates.dart lib/src/workspace/domain/templates.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
