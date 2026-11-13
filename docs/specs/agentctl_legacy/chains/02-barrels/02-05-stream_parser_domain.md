---
id: 02-05
title: "StreamParser into agents/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D18]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/stream_parser.dart
  - tool/agentctl/lib/src/agents/data/stream_parser.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agents/data/claude_cli_test.dart test/chain/presentation/agents/budget_guard_test.dart test/probe_context_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): StreamParser into agents/domain"
---
# 02-05 · StreamParser into agents/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`budget_guard.dart` and `probe_context.dart` build a `StreamParser` from `agents/domain`, not `agents/data` (D18).

## Do

- `git mv lib/src/agents/data/stream_parser.dart lib/src/agents/domain/stream_parser.dart`, body unchanged.
- Repoint every importer in `lib/` and `test/`, imports only; `orchestrator/claude.dart` re-exports the new path until 02-06.

## Don't

- Don't move `claude_cli.dart`: it runs the process and stays in `data/`.
