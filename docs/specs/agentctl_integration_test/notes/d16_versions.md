---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D16
---
# D16 · Versions

`tool/agentctl` goes one minor per agent chain (0.95.6 → 0.99.0); the root `.` package goes 0.9.4 → 0.9.5 in chain 01 and → 0.9.6 in chain 06. `integration_harness` also plans `.` 0.9.4 → 0.9.5, so whichever feature merges into `dev` second re-bases its Versions rows. (user: no objection)
