---
id: 03-01
title: "ChainRun runs git through the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19, D11, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/lock_test.dart test/self_hosting_paths_test.dart test/trusted_root_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): chainRun runs git through the git repository"
---
# 03-01 · ChainRun runs git through the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/git_repository|GitRepository]] · [[specs/agentctl_repo/notes/chain_run|ChainRun]] · [[specs/agentctl_repo/notes/run_scope|run scope]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The chain run's git commands go through an injected [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]]; the entry point resolves it from the [[specs/agentctl_repo/notes/run_scope|run scope]].

## Do

- `tool/agentctl/pubspec.yaml`: version `0.35.0` → `0.36.0` (first step of this chain).
- `ChainRun` takes `required GitRepositoryInterface git`, passes it to its `Repo` (`git: git`), and every `repo.git.<x>(...)` and raw `ws.git(...)` in `run_chain.dart` becomes `git.<x>(...).orThrow()` / `git.run(...)` with `.orThrow()`.
- `_runChain` in `entry.dart` calls `configureDependencies(GetIt.instance)` and, right after its `InfraRetry` is built, `pushRunScope(getIt, ws: ws, retry: () => retry, paths: paths)`; it passes `getIt<GitRepositoryInterface>()` to `ChainRun` and pops the scope in a `finally`.
- The earlier `Repo(ws).protectedChanges(...)` in `_runChain` (before any retry exists) becomes `Repo(ws, git: GitRepository(ws, InfraRetry())).protectedChanges(...)` (an entry point may construct, D16).
- Every `ChainRun(` construction in tests passes `git: GitRepository(<its workspace>, InfraRetry(...))`: the `chainRun` helper and the direct ones in `test/run_chain_test.dart`, and the one in `test/agentctl_codegen_test.dart` (setup only).

## Don't

- Don't change any message, ledger record or commit text.
- Don't inject `Repo`, `Ledger` or `InfraRetry` yet (07-05).
- Don't rename `repo.git` users outside `run_chain.dart`.
