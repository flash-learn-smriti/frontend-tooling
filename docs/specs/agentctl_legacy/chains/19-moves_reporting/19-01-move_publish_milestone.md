---
id: 19-01
title: "milestones into feature/presentation"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.19
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/publish_milestone.dart
  - tool/agentctl/lib/src/orchestrator/milestones.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/feature/presentation/publish_milestone_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/milestones\.dart''']
commit: "refactor(agentctl): milestones into feature/presentation"
---
# 19-01 · milestones into feature/presentation

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/milestones.dart` moves to `lib/src/feature/presentation/publish_milestone.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/milestones.dart lib/src/feature/presentation/publish_milestone.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/publish_milestone_test.dart test/feature/presentation/publish_milestone_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
