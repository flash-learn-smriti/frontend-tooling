---
id: 01-10
title: "Sandbox probes through ProcessControl"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/agent_settings.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/lock_test.dart test/orchestrator_units_test.dart test/self_hosting_paths_test.dart test/trusted_root_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(', '\bprobeNestedUserns\b', 'Process\.run\(''id''']
commit: "refactor(agentctl): sandbox probes through ProcessControl"
---
# 01-10 · Sandbox probes through ProcessControl

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/process_control|ProcessControl]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The bubblewrap probe and `id -u` go through [[specs/agentctl_repo/notes/process_control|ProcessControl]].

## Do

- Delete `probeNestedUserns` from `orchestrator/agent_settings.dart`.
- `sandboxLayout` in `orchestrator/entry.dart` takes `{ProcessControl control = const IoProcessControl(SystemClock())}` (D16: its other callers, `lib/agentctl.dart` and `commands/probe_context.dart`, stay as they are): `await control.userId().orThrow()` replaces `Process.run('id', ['-u'])`, and `control.nestedUsernsBlocked()` replaces `probeNestedUserns()`.
- Tests calling `sandboxLayout` may pass a `MockProcessControl` (setup only).

## Don't

- Don't change `needsUnixSocketWorkaround` or the layout's other fields.
- Don't touch `Platform.environment` reads (D24).
