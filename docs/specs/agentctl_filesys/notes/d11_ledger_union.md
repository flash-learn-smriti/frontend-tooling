---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D11
---
# D11 · Ledger union

[[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] is a freezed sealed domain entity in `chain/domain/entities/`: one case per row *shape* (20 + `unknown`), `agent` one case with a `reconciled` flag, `watchdog` and `gateWatchdog` two cases; `toJson` and `fromJson` hand-written (json_serializable cannot reproduce conditional keys, a written `null` and `0` vs `0.0`), the class annotated `@Freezed(fromJson: false, toJson: false)` — freezed 4 otherwise sees a `fromJson` factory and generates JSON code that overrides the hand-written one and expects a json_serializable part. No separate DTO: the ledger is agentctl's own format. *(planner)*
