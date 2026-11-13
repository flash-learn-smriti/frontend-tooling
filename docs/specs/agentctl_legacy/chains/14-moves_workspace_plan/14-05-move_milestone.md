---
id: 14-05
title: "milestone into plan/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/milestone.dart
  - tool/agentctl/lib/src/milestone.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan/domain/milestone_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')milestone\.dart''']
commit: "refactor(agentctl): milestone into plan/domain"
---
# 14-05 · milestone into plan/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/milestone.dart` moves to `lib/src/plan/domain/milestone.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/milestone.dart lib/src/plan/domain/milestone.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/milestone_test.dart test/plan/domain/milestone_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
