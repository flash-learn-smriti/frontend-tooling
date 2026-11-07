---
id: 10-02
title: "HaltRecord requires its adapters; preflight passes clocks"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/halt_memory.dart
  - tool/agentctl/lib/src/chain/presentation/run/preflight.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator/halt_record_test.dart test/halt_memory_tree_test.dart test/chain/presentation/run/preflight_halt_memory_test.dart test/chain/presentation/run/halt_reporter_report_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): halt records take their adapters"
---
# 10-02 · HaltRecord requires its adapters; preflight passes clocks

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`HaltRecord` has no default, and preflight passes the clock `InProgress.load` will require (requirement 4).

## Do

- `halt_memory.dart`: `save({required FileStore files})`; `load({log, required FileStore files, required Clock clock})` passing `clock` to `readJson`; drop the `io_file_store.dart` import, import the domain clock.
- `preflight.dart`: `HaltRecord.load(..., clock: support.clock)` and `InProgress.load(..., clock: support.clock)`.
- Tests: `halt_reporter_report_test.dart` (1) and `orchestrator/halt_record_test.dart` (3) pass the adapters.

## Don't

- Don't change the halt record's JSON.
