---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D13
---
# D13 · ts

The `Ledger` stamps `ts` from its `Clock`, first, as today; `toJson` never writes it; `fromJson` reads it into the row's `ts` field (every case has one). *(planner)*
