---
id: 09-05
title: "Supervisor's process control required; entry passes its adapters"
packages: [tool/agentctl]
tdd: refactor
decisions: [D13, D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/orchestrator/supervisor.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/supervision_test.dart test/lock_test.dart test/self_hosting_paths_test.dart test/import_order_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): Supervisor takes its process control"
---
# 09-05 · Supervisor's process control required; entry passes its adapters

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The run-chain entry passes every adapter its early constructions need, and `Supervisor` has no default (requirement 4).

## Do

- `entry.dart`: `RunLock.acquireAll([...], locks: const IoLockStore(), clock: const SystemClock())`; `Supervisor(control: const IoProcessControl(SystemClock()))`; every `InfraRetry(` (the `git`, the `gitFor` lambda and the main `retry`) gets a clock — `const SystemClock()` before `configureDependencies`, its `clock` after; `StatusFile(..., files: ws.files)`.
- `supervisor.dart`: `Supervisor({required this.control})`; drop the two `workspace/data/` imports.
- Tests: `supervision_test.dart` (4) and `_interruptible.dart` (1) pass `control:`.

## Don't

- Don't move a construction before `configureDependencies`' line or after it.
