---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D11
---
# D11 · Green may build the app twice

Green runs the planned integration file and then a `verify:` command naming the same file; the second, warm build is accepted rather than de-duplicated. (user: no objection)
