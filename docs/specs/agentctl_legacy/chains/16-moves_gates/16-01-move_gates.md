---
id: 16-01
title: "gate_runner into gates/domain"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.16
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/gates.dart
  - tool/agentctl/lib/src/orchestrator/gate_runner.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator/gate_fingerprint_test.dart test/chain/presentation/gates/gate_runner_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/gate_runner\.dart''']
commit: "refactor(agentctl): gate_runner into gates/domain"
---
# 16-01 · gate_runner into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/gate_runner.dart` moves to `lib/src/gates/domain/gates.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/gate_runner.dart lib/src/gates/domain/gates.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).
- Regenerate: the container names the old path.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
