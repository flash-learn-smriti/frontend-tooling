---
id: 03-02
title: "Feature lifecycle runs git through the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19, D11, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/feature.dart
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/orchestrator/tracking.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature_finish_test.dart test/lifecycle_test.dart test/publish_plan_test.dart test/restack_test.dart test/tracking_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): feature lifecycle runs git through the git repository"
---
# 03-02 · Feature lifecycle runs git through the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/run_scope|run scope]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`feature.dart` builds no `Repo` and runs no raw git; `lib/agentctl.dart` composes from the [[specs/agentctl_repo/notes/run_scope|run scope]].

## Do

- `run` in `lib/agentctl.dart` calls `configureDependencies(GetIt.instance)` and `pushRunScope(getIt, ws: ws, retry: () => retry)` right after `Workspace.discover` (the retry stays lazy), and pops it in a `finally`.
- Every function of `feature.dart` that built `Repo(ws)` or `Repo(ws, read: read)` takes `Repo Function(Workspace ws, {String Function(String rel)? read}) repoFor` instead and passes its `read` through; `agentctl.dart` passes `(w, {read}) => Repo(w, git: GitRepository(w, retry), read: read)` (an entry point may construct, D16).
- `createChainIssue` is also called from `ghSync` in `tracking.dart`: that call passes a `repoFor` too (`ghSync` gets one from `agentctl.dart`).
- `repo.git.<x>(...)` becomes `repo.gitRepository.<x>(...).orThrow()`; a raw `ws.git(...)` or `wt.git(...)` becomes `repoFor(<that workspace>).gitRepository.run(...)` (or `.out`) with `.orThrow()`.
- Tests of `featureStart`, `publishPlan`, `rollback`, `featureFinish` pass a `repoFor` (setup only).

## Don't

- Don't change `copyLocalEnv`, `writeDummyEnv` or any file I/O (follow-up feature).
- Don't touch the `GitHub`/`Board` calls (04-05).
