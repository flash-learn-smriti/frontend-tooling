---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D3
---
# D3 · At most four cases per integration file

All cases of an integration file share one app process and each launches the app once, so plan-check caps an integration file at 4 cases (a `test/` file keeps 6). The [[specs/agentctl_integration_test/notes/device_budgets|device budgets]] are sized to a cold Linux build plus four launches. (user)
