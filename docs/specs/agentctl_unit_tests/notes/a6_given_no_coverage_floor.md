---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A6
---
# A6 · Given no coverage_floor

Given no `coverage_floor`, when the agentctl suite passes, then its coverage is reported
in the summary (`agentctl coverage 88.3%`) and the data and never fails the gate.
