---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A6
---
# A6 · Given every ledger row kind as

Given every ledger row kind as the orchestrator writes it today, when
`jsonEncode(row.toJson())`, then the string equals the literal the current map literal
produces (`ts` first when written by the `Ledger`, conditional keys only when present,
`cost_usd` `0` on a reconciled agent row); `InProgress`, `HaltRecord` and `LockRecord`
JSON likewise.
