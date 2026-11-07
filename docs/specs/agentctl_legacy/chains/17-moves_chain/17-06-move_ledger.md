---
id: 17-06
title: "ledger into chain/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/ledger.dart
  - tool/agentctl/lib/src/orchestrator/ledger.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/domain/ledger_test.dart test/chain/domain/in_progress_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/ledger\.dart''']
commit: "refactor(agentctl): ledger into chain/domain"
---
# 17-06 · ledger into chain/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/ledger.dart` moves to `lib/src/chain/domain/ledger.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/ledger.dart lib/src/chain/domain/ledger.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/orchestrator/ledger_test.dart test/chain/domain/ledger_test.dart`; `git mv test/orchestrator/in_progress_test.dart test/chain/domain/in_progress_test.dart`.
- `git mv` its `.freezed.dart` twin alongside, then regenerate.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
