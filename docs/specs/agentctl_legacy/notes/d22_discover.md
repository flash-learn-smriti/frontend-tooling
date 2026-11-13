---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D22
---
# D22 · finding the root

`Workspace.discover` is deleted. `lib/agentctl.dart` asks `topLevel()` of a `GitRepository` over `Workspace('.', …)` (no `Directory.current`, which is direct I/O), then builds the workspace at the answer. *(planner)*
