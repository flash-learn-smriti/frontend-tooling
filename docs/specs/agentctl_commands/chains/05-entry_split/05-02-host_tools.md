---
id: 05-02
title: "Host tools"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/host_tools.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/workflow_git_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): host tool checks and the pinned git dir into workspace/domain"
---
# 05-02 · Host tools

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

The host checks every lifecycle command and the chain run share live in `workspace/domain/host_tools.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/workspace/domain/host_tools.dart`: `requiredTools`, `sandboxPath`, `sandboxTools`, `toolsOffSandboxPath`, `requireTools`, `pinGitDir`, bodies unchanged (they reach the host through `Workspace` and `gitDirOf`, both legacy).
- `lib/src/orchestrator/entry.dart`: delete them and import the new file.
- Repoint `lib/agentctl.dart` (`requireTools`) and the tests (`orchestrator_units_test.dart`: `requiredTools`, `toolsOffSandboxPath`; `workflow_git_test.dart`: `pinGitDir`) — import-only.

## Don't

- Don't change a tool name, the sandbox `PATH` or an error message.
