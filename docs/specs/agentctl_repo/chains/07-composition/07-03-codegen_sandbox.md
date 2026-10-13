---
id: 07-03
title: "agentctl codegen on SandboxLauncher"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/agentctl_codegen.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/lock_test.dart test/self_hosting_paths_test.dart test/trusted_root_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): agentctl codegen through SandboxLauncher"
---
# 07-03 · agentctl codegen on SandboxLauncher

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/sandbox_launcher|SandboxLauncher]] · [[specs/agentctl_repo/notes/chain_run|ChainRun]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

Nothing but [[specs/agentctl_repo/notes/sandbox_launcher|SandboxLauncher]] builds a `bash run.sh …` command line.

## Do

- `agentctlCodegen(ws, launcher, env)` calls `launcher.run(['dart', 'run', 'build_runner', 'build', '-d'], cwd: <tool/agentctl>, env: {...env, 'AGENT_SELF_HOSTING': '1'})`.
- `ChainRun` takes `required SandboxLauncher launcher` and passes it from `_agentctlCodegen`; `_runChain` passes the launcher it built in 07-02.
- Every `ChainRun(` construction in tests (the `chainRun` helper, the direct ones in `test/run_chain_test.dart`, the one in `test/agentctl_codegen_test.dart`) passes a `RunShLauncher` or the launcher mock from `test/support/mocks.dart` (setup only).

## Don't

- Don't change when codegen runs or what is committed.
