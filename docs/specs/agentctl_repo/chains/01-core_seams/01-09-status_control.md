---
id: 01-09
title: "Process liveness through ProcessControl"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/status.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/supervision_test.dart"
forbid: ['\bprint\(', '\bprocessAlive\b']
commit: "refactor(agentctl): process liveness through ProcessControl"
---
# 01-09 · Process liveness through ProcessControl

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/process_control|ProcessControl]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`agentctl status` asks [[specs/agentctl_repo/notes/process_control|ProcessControl]] whether a run's pid is alive.

## Do

- Delete `processAlive` from `orchestrator/status.dart`.
- `lib/agentctl.dart` passes `alive: const IoProcessControl(SystemClock()).isAlive` where it passed `processAlive` (an entry point may construct, D16).
- Tests that passed `processAlive` pass an `IoProcessControl`'s `isAlive` instead.

## Don't

- Don't change `StatusFile` or `StatusReport` (07-06 gives `StatusFile` a clock).
