---
id: 03-03
title: "Restack and feature-run on the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/stack.dart
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature_run_test.dart test/restack_test.dart test/stack_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): restack and feature-run on the git repository"
---
# 03-03 · Restack and feature-run on the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`stack.dart` builds no `Repo`.

## Do

- `restack`, `featureRun` and `finishStack` take `Repo repo` where they built `Repo(ws)`; `lib/agentctl.dart` and `run_chain.dart` pass theirs (`ChainRun` has its `repo`).
- Every `repo.git.<x>(...)` in `stack.dart` (`out`, `branch`, `branchExists`, …) becomes `repo.gitRepository.<x>(...).orThrow()`.
- `agentctl.dart` builds the `Repo` as in 03-02 (`Repo(ws, git: getIt<GitRepositoryInterface>())`).

## Don't

- Don't change `everyChainReady` or `commentDrift` beyond their git calls.
- In `run_chain.dart`, change only the `restack`/`finishStack` calls.
