---
id: 07-05
title: "ChainRun gets Repo, Ledger and InfraRetry injected"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/lock_test.dart test/self_hosting_paths_test.dart test/trusted_root_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): inject Repo, Ledger and InfraRetry into ChainRun"
---
# 07-05 · ChainRun gets Repo, Ledger and InfraRetry injected

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/run_scope|run scope]] · [[specs/agentctl_repo/notes/chain_run|ChainRun]] · [[specs/agentctl_repo/notes/infra_retry|InfraRetry]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`ChainRun` constructs none of its collaborators; a run has one `Ledger` ([[specs/agentctl_repo/notes/run_scope|run scope]]).

## Do

- `ChainRun` takes `required Repo repo`, `required Ledger ledger` and `required InfraRetry infra` (not `retry`: that name is the `--retry` flag); the `late final` constructions of `infra`, `repo` and `ledger` go.
- `_runChain` passes its one `Ledger` (also registered in the run scope: `pushRunScope(..., ledger: ledger)`), its `InfraRetry`, and a `Repo(ws, git: getIt<GitRepositoryInterface>(), secrets: secrets, retry: retry, log: log, record: ledger.append, read: root.read)` built as `ChainRun` built it.
- Every `ChainRun(` construction in tests builds them the same way (setup only).

## Don't

- Don't change a ledger record, a retry or a commit.
- Don't move `ChainRun` (agentctl_chain_run_split).
