---
id: 02-04
title: "StreamEvent into agents/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D18]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/entities/stream_event.dart
  - tool/agentctl/lib/src/agents/data/models/stream_event.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agents/domain/entities/stream_event_test.dart test/agents/data/claude_cli_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): StreamEvent into agents/domain"
---
# 02-04 · StreamEvent into agents/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The stream events a parser yields are domain entities, so the parser can follow them into `agents/domain` (D18).

## Do

- `git mv lib/src/agents/data/models/stream_event.dart lib/src/agents/domain/entities/stream_event.dart`, body unchanged.
- Repoint every importer in `lib/` and `test/`, imports only.
- `git mv test/agents/data/models/stream_event_test.dart test/agents/domain/entities/stream_event_test.dart`.
- `git mv` its `.freezed.dart` twin alongside, then regenerate.

## Don't

- Don't change a field or a factory of the union.
