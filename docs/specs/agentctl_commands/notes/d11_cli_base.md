---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D11
---
# D11 · CLI base

`AgentctlCommand`, `GateCommand` and `AgentctlRunner` live in `lib/src/core/cli/`, importing `package:args`, `core/` and legacy files only. *(planner)*
