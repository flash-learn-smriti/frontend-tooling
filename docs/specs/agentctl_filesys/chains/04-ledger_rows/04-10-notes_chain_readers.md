---
id: 04-10
title: "Run notes and ChainRun on rows"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_notes.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/run_notes_test.dart test/core/layout/import_rules_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): run notes and chain run read LedgerRows"
---
# 04-10 · Run notes and ChainRun on rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/agent_row|AgentRow]] · [[specs/agentctl_filesys/notes/chain_run|ChainRun]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

Every `lib/` reader of the ledger works on typed rows; `ledger.read()` is called only by tests.

## Do

- `run_notes.dart`: `failuresIn(List<LedgerRow> records, {topic, chain})` over `HaltRow` and failed `GateRow`s (`key` empty ↔ today's null `key`: use `row.key.isEmpty ? null : row.key` where the old code checked for null); `chainRunNote` and `haltTelemetry` take rows (`ledger.rows()` inside `chainRunNote`); drop the 04-09 conversion.
- `run_chain.dart` reads: `failuresIn(ledger.rows(), …)`, `haltTelemetry(ledger.rows())`; the `pass.rung >= 3` check over `PassRow`; `_runs(key)` → `ledger.agentRows.where((r) => r.key == key)` and `_spent` and its other users on `AgentRow` fields; the chain-gate-ran check over `GateRow`; the override check over `OverrideRow`.
- `reconcileLedger`: `final rows = ledger.rows()`; `launched` from `AgentRow.launch`; `recorded` from `AgentRow.usage` per `session`; the loop over `LaunchRow`s copying `key, role, rung, attempt, model, effort, launch` from the typed row into the reconciled `AgentRow`.
- `test/run_notes_test.dart`: a fixture passed to `failuresIn`/`chainRunNote` is wrapped with `LedgerRow.fromJson` (receiver change); `run_chain_test.dart` keeps asserting on `ledger.read()` maps.

## Don't

- Don't change what `reconcileLedger` writes (04-06 pinned it); only its reads move.
