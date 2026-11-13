---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D24
---
# D24 · GateCall sites

The phases, chain gate, review pipeline, finding fixer and arbiter build argv with `GateCall….toArgs()` (09-02 … 09-05); `Gates`, `SandboxedGates`, `GateRunner.runGate` and `Ladder.climb(gate:)` keep their `List<String>`. *(planner)*
