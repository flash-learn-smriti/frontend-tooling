---
id: 14-07
title: "step_context into gates/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/step_context.dart
  - tool/agentctl/lib/src/step_context.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/domain/step_context_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')step_context\.dart''']
commit: "refactor(agentctl): step_context into gates/domain"
---
# 14-07 · step_context into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/step_context.dart` moves to `lib/src/gates/domain/step_context.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/step_context.dart lib/src/gates/domain/step_context.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/step_context_test.dart test/gates/domain/step_context_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
