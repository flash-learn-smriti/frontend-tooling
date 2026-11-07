---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D2
---
# D2 · everything in one feature

The whole requirement stays in this feature — moves, barrels, typedefs, raw git calls, `const` defaults, environment reads, `entry.dart`, `legacyFolders` — with no prerequisite `check` change: a move lists both its paths, so one file moves per step. 132 steps in 20 chains. (user, asked twice with the traced count)
