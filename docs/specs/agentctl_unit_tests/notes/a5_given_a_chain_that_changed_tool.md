---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A5
---
# A5 · Given a chain that changed tool/agentctl

Given a chain that changed `tool/agentctl` and a floor of 88.7, when the agentctl suite
passes at 88.3 %, then the check `agentctl_coverage` passes and the green summary ends
`agentctl coverage 88.3% (floor 88.7%)`; at 88.1 % the gate fails with `failed: agentctl_coverage`
and its data's `agentctl_coverage` reads `88.1% (881/1000 lines), floor 88.7%`.
