---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# ClaudeCli

Launches `claude -p` in the worktree; the `data/` implementation of [[specs/agentctl_repo/notes/agent_runner|AgentRunner]].

Where it lives: `tool/agentctl/lib/src/orchestrator/claude.dart` today; `tool/agentctl/lib/src/agents/data/claude_cli.dart` from 06-06.

## Facts

- Returns `Either` from 06-05 (a launch that cannot start is `Left(Failure.process(executable, 127, …))`, D20).
- Gets `Clock` and `ProcessControl` in 06-07 ([[specs/agentctl_repo/notes/clock|Clock]], [[specs/agentctl_repo/notes/process_control|ProcessControl]]); built only by the entry points (`probe-context` gets a factory for it from `lib/agentctl.dart` since 06-04).

## Decisions

D20, D16.
