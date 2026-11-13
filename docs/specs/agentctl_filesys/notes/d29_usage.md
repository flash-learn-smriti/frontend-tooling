---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D29
---
# D29 · Usage

`Usage` moves to `chain/domain/entities/usage.dart` (hand-written as today) with an `export` from `ledger.dart`, so `LedgerRow` doesn't import a legacy file. *(planner)*
