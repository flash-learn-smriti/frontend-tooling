---
id: 02-06
title: "Git and Repo delegate to the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D7, D19, D27]
read: []
files:
  - tool/agentctl/lib/src/git.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/layout/line_cap_test.dart test/estimates_test.dart test/repo_retry_test.dart test/self_hosting_paths_test.dart test/structure_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): Git and Repo on the git repository"
---
# 02-06 · Git and Repo delegate to the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`Git` and `Repo` keep their API and texts but run every git command through [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]]; `repo.dart` leaves the line-cap allowlist.

## Do

- `Git(Workspace ws, {GitRepositoryInterface? repository})`: `repository ?? GitRepository(ws, InfraRetry())` (temporary, [[specs/agentctl_repo/notes/additive_migration|additive migration]]); each method is `repository.<same>(...).orThrow()`.
- `Repo` takes `{GitRepositoryInterface? git}` (default `GitRepository(ws, retry ?? InfraRetry())`), exposes it as `final GitRepositoryInterface gitRepository`, builds its `git` field as `Git(ws, repository: gitRepository)`, and delegates `fetch`, `push`, `remoteBranchExists`, `isAncestor`, `commitsSince` and `merge` with `.orThrow()`.
- `Repo`'s policy (`commit`, scope, drift, deletes, secrets, `protectedChanges`) stays as it is.
- If `orchestrator/repo.dart` ends at 400 lines or fewer, drop its `lineCapAllowlist` entry (D27).

## Don't

- Don't change any `GateError`/`Halt` text or which calls retry.
- Don't change `Repo`'s other constructor parameters.
