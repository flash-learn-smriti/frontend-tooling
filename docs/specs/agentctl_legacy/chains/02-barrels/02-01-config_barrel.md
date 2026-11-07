---
id: 02-01
title: "config.dart deleted"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.2
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/config.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/config_test.dart test/chain/domain/entities/budgets_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): delete the config barrel"
---
# 02-01 · config.dart deleted

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No importer reaches the five config entities it re-exports through `lib/src/config.dart`, so the boundary check judges the real import.

## Do

- Delete `lib/src/config.dart` (the five config entities it re-exports).
- Every importer in `lib/`, `bin/` and `test/` imports the files it actually uses instead, imports only; an area `domain/` or `presentation/` file never imports another area's `data/`.
- The entities: `chain/domain/entities/agentctl_config.dart`, `budgets.dart`, `ladder_config.dart`, `gates/domain/entities/forbid_rule.dart`, `github/domain/entities/board_config.dart`.

## Don't

- Don't replace it with another barrel or an `export` in an importer.
