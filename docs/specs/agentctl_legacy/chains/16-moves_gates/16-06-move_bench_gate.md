---
id: 16-06
title: "bench into gates/presentation"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/bench_gate.dart
  - tool/agentctl/lib/src/commands/bench.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace_gate_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')commands/bench\.dart''']
commit: "refactor(agentctl): bench into gates/presentation"
---
# 16-06 · bench into gates/presentation

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/commands/bench.dart` moves to `lib/src/gates/presentation/bench_gate.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/commands/bench.dart lib/src/gates/presentation/bench_gate.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- No test moves with it ([[specs/agentctl_legacy/notes/placement_map|placement map]]).

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
