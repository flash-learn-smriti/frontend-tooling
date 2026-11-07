---
id: 11-02
title: "featureStart takes a clock; its workspaces pass files"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/feature_start.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_start_command.dart
  - tool/agentctl/lib/src/workspace/domain/host_tools.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/lifecycle_test.dart test/workflow_git_test.dart test/orchestrator/clock_sites_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): feature-start passes its adapters"
---
# 11-02 · featureStart takes a clock; its workspaces pass files

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The `Workspace(` callers that relied on the default pass `files`, and `markResolved` gets a clock (requirement 4).

## Do

- `feature_start.dart`: `required Clock clock`; `markResolved(wtWs, clock: clock)`; `repoFor(Workspace(mono, ws.shell, files: ws.files))`.
- `feature_start_command.dart`: `clock: GetIt.instance<Clock>()`.
- `host_tools.dart`: `pinGitDir` returns `Workspace(ws.root, ws.shell, gitDir: dir, files: ws.files)`.
- `test/lifecycle_test.dart`: its six `featureStart` calls pass `clock:` (the test's `FakeClock` or `const SystemClock()`).

## Don't

- Don't change what feature-start creates.
