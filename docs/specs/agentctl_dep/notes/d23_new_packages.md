---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D23
---
# D23 · New packages

A package without a pubspec at the baseline needs only a well-formed first version, and the state rules start it with no dependencies and no Flutter. Agents can no longer write a pubspec, so a new package is scaffolded in a human step; `DepsApplier` refuses a package with no directory. *(planner, plan-critic)*
