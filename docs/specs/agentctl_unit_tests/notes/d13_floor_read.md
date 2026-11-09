---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D13
---
# D13 · Floor read

`ChainGateCommand` reads the floor from the worktree's `docs/specs/<topic>/requirements.md` and passes it to `workspaceGate(…, coverageFloor:)`; agents cannot write `docs/`. *(planner)*
