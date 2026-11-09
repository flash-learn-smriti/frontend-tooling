---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A1
---
# A1 · Given the test case names and

Given the test case names and the assertion total of `tool/agentctl/test` at a
step's base, when a `tdd: refactor` step ends, then every name still exists (file and group
ignored) and the assertion total is not lower.
