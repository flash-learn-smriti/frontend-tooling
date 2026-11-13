---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A7
---
# A7 · Given each GateCall of the gate

Given each `GateCall` of the gate call note, when `toArgs()` runs, then it equals
today's argv (for example `GateCall.red('t', '01-02', fix: true)` →
`['red', 't', '01-02', '--fix']`), and parsing it through the runner selects the command
named by its first element with no usage error.
