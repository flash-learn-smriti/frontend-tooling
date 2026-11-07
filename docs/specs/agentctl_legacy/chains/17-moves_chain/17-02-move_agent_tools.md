---
id: 17-02
title: "agent_tools into gates/presentation"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/agent_tools.dart
  - tool/agentctl/lib/src/commands/agent_tools.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/presentation/agent_tools_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')commands/agent_tools\.dart''']
commit: "refactor(agentctl): agent_tools into gates/presentation"
---
# 17-02 · agent_tools into gates/presentation

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/commands/agent_tools.dart` moves to `lib/src/gates/presentation/agent_tools.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/commands/agent_tools.dart lib/src/gates/presentation/agent_tools.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/agent_tools_test.dart test/gates/presentation/agent_tools_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
