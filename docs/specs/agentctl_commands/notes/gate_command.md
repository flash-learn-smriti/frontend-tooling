---
tags:
  - spec-note
topic: agentctl_commands
kind: component
---
# GateCommand

The base of every command that prints a verdict: it owns the shared tail today's `switch`
ran after every gate case.

Where it lives: `lib/src/core/cli/agentctl_command.dart`, beside `AgentctlCommand`, from 07-01.

## Facts

- `GateCommand extends AgentctlCommand`; a subclass implements `Future<GateResult> gate()`.
- `run()`: when `docs/specs/<reportTopic>` exists it calls `writeReport(ws.root, reportTopic,
  reportName(result), result, files: ws.files)`; it writes `jsonEncode(result.toJson(report:
  …))` as one line to `out` and returns `ok ? 0 : 1`.
- `reportTopic` is the first positional, or `'_'` when there is none.
- `reportName(result)` defaults to the command's `name`; the step gates override it with their
  case's `name = …` expression (`<step>-red`, `<step>-check`, `chain-gate-<chain>`,
  `<step>-<result.gate>` for polish).
- `workspace` is `GetIt.instance<Workspace>()`, overridable in tests.

## Decisions

D11, D12
