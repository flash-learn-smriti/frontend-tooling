---
tags:
  - spec-note
topic: agentctl_repo
kind: entity
---
# AgentOutcome

How one agent launch ended: session, subtype, structured output, usage, cost, turns, denials, watchdog.

Where it lives: `tool/agentctl/lib/src/orchestrator/claude.dart` today; `agents/domain/entities/agent_entities.dart` from 06-03.

## Facts

- Becomes freezed with the same named parameters and defaults (06-03, [[specs/agentctl_repo/notes/agent_runner|AgentRunner]]); `status` and `transient` getters stay.

## Decisions

D22.
