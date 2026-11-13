---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D27
---
# D27 · Properties

No `fuzzProperty` cases: `fuzz_support` depends on Flutter and `tool/agentctl` is pure Dart. The new parsing in 01-01 and 01-03 is pinned by example cases, edge values included. *(planner)*
