---
id: 19-03
title: "run_notes into reporting/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/reporting/domain/run_notes.dart
  - tool/agentctl/lib/src/orchestrator/run_notes.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/reporting/domain/run_notes_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/run_notes\.dart''']
commit: "refactor(agentctl): run_notes into reporting/domain"
---
# 19-03 · run_notes into reporting/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/run_notes.dart` moves to `lib/src/reporting/domain/run_notes.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/run_notes.dart lib/src/reporting/domain/run_notes.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/run_notes_test.dart test/reporting/domain/run_notes_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
