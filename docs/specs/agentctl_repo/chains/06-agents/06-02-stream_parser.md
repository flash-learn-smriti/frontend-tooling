---
id: 06-02
title: "StreamParser on stream events"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D7, D27]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/claude.dart
  - tool/agentctl/lib/src/agents/data/stream_parser.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/layout/line_cap_test.dart test/orchestrator_units_test.dart test/probe_context_test.dart test/structure_test.dart test/supervision_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): StreamParser on stream events"
---
# 06-02 · StreamParser on stream events

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/agent_runner|AgentRunner]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`StreamParser` lives in `agents/data/` and builds its state from `StreamEvent`s; `claude.dart` leaves the allowlist ([[specs/agentctl_repo/notes/agent_runner|AgentRunner]]).

## Do

- Move `StreamParser` to `lib/src/agents/data/stream_parser.dart`; `add` calls `StreamEvent.fromLine` and switches on the event; public API and results unchanged.
- `orchestrator/claude.dart` `export`s it.
- If `orchestrator/claude.dart` ends at 400 lines or fewer, drop its `lineCapAllowlist` entry (D27).

## Don't

- Don't change `AgentOutcome`, `ClaudeCli` or what `onEvent` logs.
