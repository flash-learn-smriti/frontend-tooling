---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# ChainRun

The chain driver (`tool/agentctl/lib/src/orchestrator/run_chain.dart`, about 3.9k lines,
allowlisted). Split by `agentctl_chain_run_split`, after this feature.

## Facts

- Holds `ws`, `paths`, `ledger`, `clock`, `status`; every file access of its own (needs-sync,
  crash log, halt file, transcript read-back, chain notes dir, ledger copy, bench, review
  state, disputes, allow-removed, history) goes through `ws.files` or the state-file helpers.
- Writes 18 ledger row shapes and reads the ledger in `reconcileLedger`, the wrap-up, the
  halt report and the budget check.
- `test/run_chain_test.dart` imports it directly and takes about 13 minutes: never in a
  `verify:`.

## Decisions

D21.
