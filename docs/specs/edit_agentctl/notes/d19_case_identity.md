---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D19
---
# D19 · Case identity

The multiset of non-`group` declaration names over the package's test files at `StepContext.base()`, file and group ignored. A name whose count drops is lost → `lost_cases`; a drop in the package's total `assertionCount` → `weakened_tests`; both human-only → halt (A25, A26, A29). *(planner: multiset, groups ignored, assertion total)*
