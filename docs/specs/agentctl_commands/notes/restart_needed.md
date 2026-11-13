---
tags:
  - spec-note
topic: agentctl_commands
kind: entity
---
# RestartNeeded

The exception a self-hosted run throws when the trusted root no longer matches the merge-base
with `dev`: the launcher restarts it.

Where it lives: `lib/src/orchestrator/trusted_root.dart`.

## Facts

- `lib/agentctl.dart` catches it around the whole command: `<reason>; restarting from the
  trusted root` on stderr, exit 75 (`ChainRun.restartCode`).
- `AgentctlRunner.dispatch` does not catch it; it propagates from `run-chain`, `feature-run`
  and the topic setup to that handler, unchanged.

## Decisions

D11, D14
