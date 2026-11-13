---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D14
---
# D14 · what the scan lists

The scan lists only entries whose value is a string (a version constraint); sdk, path, workspace and other map or null sources are skipped. Members in the root `workspace:` order, then the root pubspec with its `dependency_overrides`; pub's text capped at 40 lines, else its last 15. *(planner)*
