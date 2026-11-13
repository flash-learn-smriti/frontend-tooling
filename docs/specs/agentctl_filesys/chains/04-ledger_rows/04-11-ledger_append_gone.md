---
id: 04-11
title: "Delete Ledger.append"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/ledger.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/ledger_test.dart test/state_file_test.dart test/secrets_test.dart test/run_notes_test.dart"
forbid: ['\bprint\(', 'void append\(', 'get agentRuns']
forbid_tests: ['ledger\.append\(']
commit: "refactor(agentctl): delete Ledger.append"
---
# 04-11 · Delete Ledger.append

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

A ledger line can only be written as a typed row.

## Do

- Delete `Ledger.append(Map)` and the map-typed `agentRuns`; keep `read()` (raw maps, `skippedLines`), `record`, `rows` and `agentRows`.
- Tests that wrote fixtures with `ledger.append({...})` (`run_chain_test.dart`, `orchestrator_units_test.dart`, `secrets_test.dart`, `run_notes_test.dart`) write them with `ledger.record(LedgerRow.fromJson({...}))` or the typed constructor — setup only; a fixture of an unknown kind becomes `LedgerRow.unknown(raw: …)`.
- `run_chain_test.dart`'s uses of the map-typed `agentRuns` move to `agentRows` (field access instead of map indexing — receiver change only). Every test case name and assertion count stays.

## Don't

- Don't delete `read()`: tests assert on raw maps and `run_notes_test` builds files by hand.
