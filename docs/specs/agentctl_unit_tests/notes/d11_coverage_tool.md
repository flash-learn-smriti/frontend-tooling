---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D11
---
# D11 · Coverage tool

`dart test --reporter json --coverage-path=coverage/lcov.info`, built into `package:test`, so no new dependency; hand-written `lib/` lines only; percent rounded down to one decimal. *(planner)*
