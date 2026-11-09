---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D23
---
# D23 · Command

`agentctl coverage <package-dir>` is a `GateCommand` over `measureCoverage` in `gates/domain/coverage.dart`, so `feature-start` (area `feature`) may import it. *(planner)*
