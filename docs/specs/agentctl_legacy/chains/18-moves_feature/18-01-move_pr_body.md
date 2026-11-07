---
id: 18-01
title: "pr_body into chain/domain"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.18
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/pr_body.dart
  - tool/agentctl/lib/src/orchestrator/pr_body.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/publish_plan_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/pr_body\.dart''']
commit: "refactor(agentctl): pr_body into chain/domain"
---
# 18-01 · pr_body into chain/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/pr_body.dart` moves to `lib/src/chain/domain/pr_body.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/pr_body.dart lib/src/chain/domain/pr_body.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
