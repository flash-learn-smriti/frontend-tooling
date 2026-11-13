---
id: 07-02
title: "Gates and the sandbox check on SandboxLauncher"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/gate_runner.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/lock_test.dart test/self_hosting_paths_test.dart test/supervision_test.dart test/trusted_root_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): gates and the sandbox check through SandboxLauncher"
---
# 07-02 · Gates and the sandbox check on SandboxLauncher

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/sandbox_launcher|SandboxLauncher]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`SandboxedGates` and `requireGateSandbox` run through [[specs/agentctl_repo/notes/sandbox_launcher|SandboxLauncher]].

## Do

- `SandboxedGates` takes a `SandboxLauncher launcher` instead of `runSh` and calls `launcher.run([bin, ...args], cwd: ws.root, env: env, timeout: budgets.gateTimeout(args.first))`; the JSON-line parsing stays.
- `requireGateSandbox(ws, sdk, launcher)` calls `launcher.run(['flutter', '--version'], cwd: ws.root, env: {'AGENT_SDK': sdk})`.
- `_runChain` builds one `RunShLauncher(ws.shell, paths)` once `paths` exists (before the run scope, which comes later; an entry point may construct, D16) and passes it to both.
- Tests pass a `RunShLauncher` over their shell or the launcher mock from `test/support/mocks.dart` (setup only).

## Don't

- Don't change the env, cwd, timeouts or the error text.
- Don't touch `agentctlCodegen` (07-03).
