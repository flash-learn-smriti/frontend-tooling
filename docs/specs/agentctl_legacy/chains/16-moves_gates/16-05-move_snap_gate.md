---
id: 16-05
title: "snap into gates/presentation"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/snap_gate.dart
  - tool/agentctl/lib/src/commands/snap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/check_gate_test.dart test/chain/presentation/phases/snap_phase_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')commands/snap\.dart''']
commit: "refactor(agentctl): snap into gates/presentation"
---
# 16-05 · snap into gates/presentation

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/commands/snap.dart` moves to `lib/src/gates/presentation/snap_gate.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/commands/snap.dart lib/src/gates/presentation/snap_gate.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
