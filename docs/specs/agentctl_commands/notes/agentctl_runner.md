---
tags:
  - spec-note
topic: agentctl_commands
kind: component
---
# AgentctlRunner

The `package:args` `CommandRunner` that dispatches every agentctl command.

Where it lives: `lib/src/core/cli/agentctl_runner.dart`, from 07-01; built in
`lib/agentctl.dart` from `GetIt.instance.getAll<AgentctlCommand>(fromAllScopes: true)`,
before the run scope is pushed. Its executable name is `agentctl` (the usage then reads
`Usage: agentctl <command> [arguments]`, which 01-02 matches).

## Facts

- `AgentctlRunner(Iterable<AgentctlCommand> commands, {StringSink? out})` adds every command
  and sets each command's `out` (stdout when null).
- `dispatch(argv)` returns the exit code: the command's; 0 for help; 2 with one JSON line on
  `out` for
  - an unknown command: `{"gate": argv.first, "ok": false, "error": "unknown command \"<x>\"\n<usage>"}`;
  - a `UsageException` (unknown flag, bad value): `{"gate": <command>, "ok": false, "error":
    "<command>: <message>\n<usage>"}`;
  - a `GateError`: `{"gate": <command>, "ok": false, "error": <message>}`.
- `RestartNeeded` and any other exception propagate to `lib/agentctl.dart`, which handles them
  as today.
- Its `usage` is generated from each command's `name` and `description`; from 08-06 it is
  what no arguments and `--help` print (D9).

## Decisions

D9, D11, D29
