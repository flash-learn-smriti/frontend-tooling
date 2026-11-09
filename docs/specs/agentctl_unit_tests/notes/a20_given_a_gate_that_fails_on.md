---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A20
---
# A20 · Given a gate that fails on

Given a gate that fails on every rung, when the chain runs, then it halts with a report
and `agent:halted`; after a human commit with `Agent-Phase: human`, the re-run runs that gate
first and finishes the chain.
