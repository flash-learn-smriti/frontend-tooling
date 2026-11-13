---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A9
---
# A9 · Given tool/agentctl with 8

Given `tool/agentctl` with 8,901 of 10,026 lines hit, when `agentctl coverage
tool/agentctl` runs, then it reports ok with summary
`tool/agentctl line coverage 88.7% (8901/10026 lines)`; when a test fails it reports not ok,
naming how many failed, with no percentage.
