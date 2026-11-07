---
id: 15-04
title: "gate_cache into gates/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/gate_cache.dart
  - tool/agentctl/lib/src/gate_cache.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/domain/gate_cache_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')gate_cache\.dart''']
commit: "refactor(agentctl): gate_cache into gates/domain"
---
# 15-04 · gate_cache into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/gate_cache.dart` moves to `lib/src/gates/domain/gate_cache.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/gate_cache.dart lib/src/gates/domain/gate_cache.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/gate_cache_test.dart test/gates/domain/gate_cache_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
