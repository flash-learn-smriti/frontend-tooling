---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# GateRow

The `gate` case of [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]]: one gate run
(`gate` is the full command line, `key` the unit or `''`, `ok`, `exit`, `summary`, `seconds`,
optional `packagesRun`/`packagesCached`).

## Facts

- `toJson` omits `key` when empty and the package counts when null; `fromJson` reads a missing
  `key` as `''` — readers that tested `key == null` test `key.isEmpty`.
- Read by `gateStatsIn` (`run_stats.dart`), `failuresIn` (`run_notes.dart`), the chain-gate
  lookup in `pr_body.dart` and the chain-gate-ran check in `run_chain.dart`.

## Decisions

D11.
