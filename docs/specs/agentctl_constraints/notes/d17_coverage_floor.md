---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D17
---
# D17 · coverage floor

`coverage_floor: 89.7` is the line coverage of `tool/agentctl/lib` from a full `dart test --coverage-path` run on 2026-11-09 (9852 of 10978 lines, 89.74 %). That run had 6 e2e failures that pass when run alone (load flakiness), so the floor is slightly conservative. *(planner)*
