---
id: 15-01
title: "refactor_cases into gates/domain"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.15
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/refactor_cases.dart
  - tool/agentctl/lib/src/refactor_cases.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/domain/refactor_cases_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')refactor_cases\.dart''']
commit: "refactor(agentctl): refactor_cases into gates/domain"
---
# 15-01 · refactor_cases into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/refactor_cases.dart` moves to `lib/src/gates/domain/refactor_cases.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/refactor_cases.dart lib/src/gates/domain/refactor_cases.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/refactor_cases_test.dart test/gates/domain/refactor_cases_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
