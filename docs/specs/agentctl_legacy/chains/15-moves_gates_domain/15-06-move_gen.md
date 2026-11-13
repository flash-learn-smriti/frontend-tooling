---
id: 15-06
title: "gen into gates/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/gen.dart
  - tool/agentctl/lib/src/commands/gen.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gen_entry_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')commands/gen\.dart''']
commit: "refactor(agentctl): gen into gates/domain"
---
# 15-06 · gen into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/commands/gen.dart` moves to `lib/src/gates/domain/gen.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/commands/gen.dart lib/src/gates/domain/gen.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).
- `bin/gen.dart` imports the new path (import-only), and `test/gen_entry_test.dart`'s `_genClosure` names `lib/src/gates/domain/gen.dart` in place of `lib/src/commands/gen.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
