---
id: 06-04
title: "feature-finish and status build their state paths"
packages: [tool/agentctl]
tdd: refactor
decisions: [D23, D24]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/feature_finish.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_finish_command.dart
  - tool/agentctl/lib/src/reporting/presentation/commands/status_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/feature_finish_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): feature-finish and status build their state paths"
---
# 06-04 · feature-finish and status build their state paths

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The commands build `StatePaths` with the container's environment and files (D24).

## Do

- `feature_finish.dart`: `required StatePaths state`, used where it built one.
- `feature_finish_command.dart`: `final state = StatePaths.forTopic(topic, host: GetIt.instance<HostEnvironment>(), files: ws.files);`, its lock on `state.runLock`, `state: state` passed.
- `status_command.dart`: `StatePaths.forTopic(topic, host: GetIt.instance<HostEnvironment>(), files: GetIt.instance<FileStore>()).status`.

## Don't

- Don't change the lock order: the topic lock before anything else.
