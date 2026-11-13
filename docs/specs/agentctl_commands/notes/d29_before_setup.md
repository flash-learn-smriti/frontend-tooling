---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D29
---
# D29 · Before setup

`--help` or `-h` anywhere, `help`, no arguments and an unknown command are answered before `Workspace.discover`, so they work outside a git checkout; flag errors come from the runner after the setup, as today's missing-argument errors do. *(planner)*
