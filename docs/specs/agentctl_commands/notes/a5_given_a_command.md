---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A5
---
# A5 · Given a command

Given a command, when it gets an unknown flag (`motion-check --bogus`), then it
prints the JSON error `motion-check: Could not find an option named "--bogus".` (first
line) and exits 2; when it gets `--since HEAD`, then it behaves as with `--since=HEAD`.
