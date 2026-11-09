---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D15
---
# D15 · In place

`InProgress` (ledger.dart) and `HaltRecord` (halt_memory.dart) become freezed where they are, persistence methods kept with store defaults; moving them with the run state is `agentctl_chain_run_split`'s. `LockRecord`, `StatusRecord`, `LedgerRow` and `Usage` are new or moved files in an area's domain. *(planner)*
