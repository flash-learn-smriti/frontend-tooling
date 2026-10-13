---
id: 01-08
title: "Supervisor and IoShell kill through ProcessControl"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/supervisor.dart
  - tool/agentctl/lib/src/workspace/data/io_shell.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature_finish_test.dart test/lock_test.dart test/motion_check_test.dart test/sdk_manifest_test.dart test/self_hosting_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): kill process groups through ProcessControl"
---
# 01-08 · Supervisor and IoShell kill through ProcessControl

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/process_control|ProcessControl]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

Process groups are killed in one place ([[specs/agentctl_repo/notes/process_control|ProcessControl]]).

## Do

- `Supervisor` takes `{ProcessControl control = const IoProcessControl(SystemClock())}` and kills through it; `IoShell` takes the same named parameter and calls `control.killGroup` on a timeout (D16: a stateless system adapter may be a const default).
- The top-level `killGroup` in `supervisor.dart` becomes a one-line forwarder to `const IoProcessControl(SystemClock()).killGroup(pid, grace: grace)`, marked `ponytail:` (ClaudeCli still calls it until 06-07); `_groupAlive` goes.
- No `DateTime.now()` or `Future.delayed` is left in `supervisor.dart`'s kill path.

## Don't

- Don't change `Interrupted`, `runInterruptible` or the supervisor's registration API.
- Don't touch `ClaudeCli` (06-07).
