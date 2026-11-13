---
id: 15-05
title: "deps into gates/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/deps.dart
  - tool/agentctl/lib/src/commands/deps.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/domain/deps_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')commands/deps\.dart''']
commit: "refactor(agentctl): deps into gates/domain"
---
# 15-05 · deps into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/commands/deps.dart` moves to `lib/src/gates/domain/deps.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/commands/deps.dart lib/src/gates/domain/deps.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/deps_test.dart test/gates/domain/deps_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
