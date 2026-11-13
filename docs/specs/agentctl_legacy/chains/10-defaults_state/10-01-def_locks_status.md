---
id: 10-01
title: "Locks and StatusFile require their adapters"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.10
decisions: [D14, D23]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/locks.dart
  - tool/agentctl/lib/src/orchestrator/status.dart
  - tool/agentctl/lib/src/reporting/presentation/commands/status_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/lock_test.dart test/orchestrator/clock_sites_test.dart test/orchestrator/status_file_record_test.dart test/supervision_test.dart test/chain/presentation/run/halt_reporter_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): locks and the status file take their adapters"
---
# 10-01 · Locks and StatusFile require their adapters

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `locks.dart` or `status.dart` (requirement 4).

## Do

- `locks.dart`: `acquire` and `acquireAll` take `required LockStore locks, required Clock clock`; drop both `workspace/data/` imports.
- `status.dart`: `StatusFile({required this.clock, required this.files})`; `load` and `read` take `{required FileStore files, required Clock clock}` and pass `clock` to `readJson`; drop both imports.
- `status_command.dart`: `StatusFile.read(file, files: GetIt.instance<FileStore>(), clock: GetIt.instance<Clock>())`.
- Tests: `_hold_lock.dart`, `lock_test.dart` (3), `clock_sites_test.dart` (1) pass the lock adapters; `StatusFile(` (6) and `StatusFile.load` (8 in 7 files) pass theirs.

## Don't

- Don't change the status file's JSON.
