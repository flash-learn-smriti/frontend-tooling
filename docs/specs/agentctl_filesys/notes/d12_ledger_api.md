---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D12
---
# D12 · Ledger API

`Ledger.record(LedgerRow)` and `rows()` are added; `read()` (raw maps) stays for tests and `skippedLines`; `append(Map)` is deleted once every writer moved. Readers (`run_stats`, `run_notes`, `pr_body`, `ChainRun`) take `List<LedgerRow>`. (user: readers; planner: names)
