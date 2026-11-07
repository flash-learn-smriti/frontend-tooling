---
id: 09-07
title: "Lock commands pass the lock store and clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/commands/rollback_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_finish_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/restack_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/restack_test.dart test/feature_finish_test.dart test/core/cli/command_table_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): lock commands pass their adapters"
---
# 09-07 · Lock commands pass the lock store and clock

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Every `RunLock.acquire` caller passes its adapters, so 10-01 can drop the defaults.

## Do

- Each command: `RunLock.acquire(..., locks: GetIt.instance<LockStore>(), clock: GetIt.instance<Clock>())`.

## Don't

- Don't change a lock path.
