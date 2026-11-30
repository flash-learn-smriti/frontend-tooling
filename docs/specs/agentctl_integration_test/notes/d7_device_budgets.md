---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D7
---
# D7 · New device budgets

Device cases are capped at 5 minutes each (by the test's own `timeout:`, [[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]); two new `budgets:` keys, `device_file_minutes` (30, raised from 20 after the probe so four capped cases plus the build fit) for one device file run and `device_gate_minutes` (75, raised from 60 so green's two runs fit) for every step gate of a step with an integration file ([[specs/agentctl_integration_test/notes/device_budgets|device budgets]]). (user)
