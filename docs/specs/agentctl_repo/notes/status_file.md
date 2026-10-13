---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# StatusFile

The run's status file `agentctl status` reads (pid, chain, unit, state, last event).

Where it lives: `tool/agentctl/lib/src/orchestrator/status.dart`, `class StatusFile`.

## Facts

- Takes `{Clock clock = const SystemClock()}` instead of `now` in 07-06 ([[specs/agentctl_repo/notes/clock|Clock]]).
- `processAlive` from the same file is deleted in 01-09 (`ProcessControl.isAlive`).

## Decisions

D12, D15.
