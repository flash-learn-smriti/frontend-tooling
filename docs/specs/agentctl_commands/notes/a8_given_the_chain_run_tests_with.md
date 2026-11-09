---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A8
---
# A8 · Given the chain-run tests with FakeGates

Given the chain-run tests with `FakeGates`, when a chain runs, then every argv
sent to the sandbox is today's (the existing `calls` assertions), and no file in
`lib/src/chain/presentation/` writes a gate argv as a list literal.
