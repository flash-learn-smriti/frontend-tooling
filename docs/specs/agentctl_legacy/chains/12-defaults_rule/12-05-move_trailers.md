---
id: 12-05
title: "trailers into workspace/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/trailers.dart
  - tool/agentctl/lib/src/orchestrator/trailers.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/data/repositories/git_repository_history_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/trailers\.dart''']
commit: "refactor(agentctl): trailers into workspace/domain"
---
# 12-05 · trailers into workspace/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/trailers.dart` moves to `lib/src/workspace/domain/trailers.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/trailers.dart lib/src/workspace/domain/trailers.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
