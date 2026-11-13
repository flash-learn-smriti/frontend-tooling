---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D32
---
# D32 · step-deps scope

`step-deps` refuses agent steps, commits locally and never pushes; the logic is `stepDeps()`, the command a thin `GateCommand`. *(planner)*
