---
id: 06-05
title: "rollback and restack build their state paths"
packages: [tool/agentctl]
tdd: refactor
decisions: [D23, D24]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/rollback.dart
  - tool/agentctl/lib/src/feature/presentation/commands/rollback_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/restack_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/restack_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): rollback and restack build their state paths"
---
# 06-05 · rollback and restack build their state paths

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The last `StatePaths.forTopic` callers pass the environment (D24).

## Do

- `rollback.dart`: `required StatePaths state`, used for `InProgress.clear`.
- `rollback_command.dart`: builds `state` with `forTopic(..., host:, files: ws.files)`, locks `state.runLock`, passes `state:`.
- `restack_command.dart`: `StatePaths.forTopic(topic, host: GetIt.instance<HostEnvironment>(), files: ws.files).runLock`.
- `test/restack_test.dart`: its `rollback` call passes `state: StatePaths(<temp dir>, files: f.ws.files)`.

## Don't

- Don't change what rollback undoes.
