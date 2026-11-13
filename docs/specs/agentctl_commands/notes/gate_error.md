---
tags:
  - spec-note
topic: agentctl_commands
kind: entity
---
# GateError

The exception for bad usage or an environment a command can't run in: exit 2 with the JSON
error line.

Where it lives: `lib/src/result.dart` (with `GateResult`); `InfraFailure` extends it.

## Facts

- `GateError(message, {transient = false})`; unchanged by this feature.
- Thrown by `AgentctlCommand.arg` (`<command>: missing <name>`), by a command whose required
  option is absent (`<command>: missing --<name>=<value>`), and by the code a command calls.
- Caught by `AgentctlRunner.dispatch` for a command's run and by `lib/agentctl.dart` for the
  setup, both printing `{"gate": <command>, "ok": false, "error": <message>}`.

## Decisions

D9, D11
