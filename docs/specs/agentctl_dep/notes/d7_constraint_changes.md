---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D7
---
# D7 · Constraint changes

Adding a package that is already a dependency, or removing one that isn't, is rejected, judged from the baseline plus every earlier step's `deps:` in plan order. (user: no objection)
