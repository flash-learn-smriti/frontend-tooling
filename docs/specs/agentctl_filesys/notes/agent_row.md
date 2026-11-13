---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# AgentRow

The `agent` case of [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]]: one `claude -p`
launch's outcome, or (`reconciled: true`) the usage a transcript shows for a launch the
orchestrator never recorded.

Where it lives: `tool/agentctl/lib/src/chain/domain/entities/ledger_row.dart`.

## Facts

- `Ledger.agentRows`, `Launch` (`run_stats.dart`), `costReport` (`pr_body.dart`) and
  `chainRunNote` read it; `reconcileLedger` (`run_chain.dart`) writes the reconciled shape
  with `costUsd: 0`, which `toJson` writes as the int `0`.
- `usage.total`, `costUsd`, `key`, `role`, `rung`, `calls`, `peakContext`, `model`, `subtype`,
  `turns`, `durationMs` are what readers use today.

## Decisions

D11, D12.
