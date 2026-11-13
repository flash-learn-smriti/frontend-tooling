---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A10
---
# A10 · Given a ledger written by today's

Given a ledger written by today's orchestrator (every kind, an unknown kind, a
half line), when `rows()`, then each row parses to the case it was written as, the unknown
kind survives as `LedgerRow.unknown`, the half line is skipped and counted, and
`run_notes_test`'s expected notes and costs are unchanged.
