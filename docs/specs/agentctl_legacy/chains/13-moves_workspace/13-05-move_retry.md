---
id: 13-05
title: "retry into workspace/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/retry.dart
  - tool/agentctl/lib/src/orchestrator/retry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/domain/retry_test.dart test/workspace/domain/retry_either_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/retry\.dart''']
commit: "refactor(agentctl): retry into workspace/domain"
---
# 13-05 · retry into workspace/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/retry.dart` moves to `lib/src/workspace/domain/retry.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/retry.dart lib/src/workspace/domain/retry.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/retry_test.dart test/workspace/domain/retry_test.dart`; `git mv test/orchestrator/retry_either_test.dart test/workspace/domain/retry_either_test.dart`.
- Regenerate: the container names the old path.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
