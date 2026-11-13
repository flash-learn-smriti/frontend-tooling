---
id: 18-03
title: "probe_context into agents/presentation"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/agents/presentation/probe_context.dart
  - tool/agentctl/lib/src/commands/probe_context.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agents/presentation/probe_context_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')commands/probe_context\.dart''']
commit: "refactor(agentctl): probe_context into agents/presentation"
---
# 18-03 · probe_context into agents/presentation

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/commands/probe_context.dart` moves to `lib/src/agents/presentation/probe_context.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/commands/probe_context.dart lib/src/agents/presentation/probe_context.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/probe_context_test.dart test/agents/presentation/probe_context_test.dart`.
- `test/import_order_test.dart`: its file list names `lib/src/agents/presentation/probe_context.dart` in place of `lib/src/commands/probe_context.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
