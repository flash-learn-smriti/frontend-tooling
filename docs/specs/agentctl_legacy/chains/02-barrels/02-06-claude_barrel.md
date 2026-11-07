---
id: 02-06
title: "claude.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/claude.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agents/data/claude_cli_test.dart test/chain/presentation/agents/budget_guard_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): delete the claude barrel"
---
# 02-06 · claude.dart deleted

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No importer reaches the agent runner, its entities, the stream parser and `ClaudeCli` through `lib/src/orchestrator/claude.dart`, so the boundary check judges the real import.

## Do

- Delete `lib/src/orchestrator/claude.dart` (the agent runner, its entities, the stream parser and `ClaudeCli`).
- Every importer in `lib/`, `bin/` and `test/` imports the files it actually uses instead, imports only; an area `domain/` or `presentation/` file never imports another area's `data/`.
- Importers import `agents/domain/agent_runner.dart`, `agents/domain/entities/agent_entities.dart`, `agents/domain/stream_parser.dart`; only `lib/agentctl.dart`, `orchestrator/entry.dart` and tests also import `agents/data/claude_cli.dart`.
- Regenerate: the container imports the barrel today ([[specs/agentctl_legacy/notes/move_rules|move rules]]).

## Don't

- Don't replace it with another barrel or an `export` in an importer.
