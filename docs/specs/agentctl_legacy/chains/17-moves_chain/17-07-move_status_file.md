---
id: 17-07
title: "status into chain/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/status_file.dart
  - tool/agentctl/lib/src/orchestrator/status.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/domain/status_file_record_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/status\.dart''']
commit: "refactor(agentctl): status into chain/domain"
---
# 17-07 · status into chain/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/status.dart` moves to `lib/src/chain/domain/status_file.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/status.dart lib/src/chain/domain/status_file.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/orchestrator/status_file_record_test.dart test/chain/domain/status_file_record_test.dart`.
- Regenerate: the container names the old path.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
