---
id: 05-02
title: "GitHubIssues adapter"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D27]
read: []
files:
  - tool/agentctl/lib/src/github/data/repositories/github_issues.dart
  - tool/agentctl/lib/src/orchestrator/github.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/layout/line_cap_test.dart test/feature_finish_test.dart test/secrets_test.dart test/stack_test.dart test/structure_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): issue and milestone half of GhCli into GitHubIssues"
---
# 05-02 · GitHubIssues adapter

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The issue, milestone, label and link half of `GhCli` returns `Either` from a `data/` class ([[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]]).

## Do

- Move `findIssue`, `createIssue`, `issue`, `editIssue`, `findMilestone`, `createMilestone`, `updateMilestone`, `milestoneIssues`, `closeMilestone`, `setMilestone`, `blockedBy`, `addBlockedBy`, `addSubIssue`, `closeIssue`, `ensureLabel` into `GitHubIssues(Workspace ws, InfraRetry retry)` (running `gh` with `ws.shell` in `ws.root`), returning `Either` through `ghCommand` and the DTOs of 04-02.
- `GhCli` keeps its API: it holds a `GitHubIssues` and forwards those methods with `.orThrow()`.
- Same `gh` arguments, idempotency checks and texts; `github_cli_test.dart` passes unchanged. Each query keeps the fields it asks `gh` for today: an entity built from a query that didn't fetch the title keeps an empty title.
- If `orchestrator/github.dart` ends at 400 lines or fewer, drop its `lineCapAllowlist` entry (D27).

## Don't

- Don't move the PR, comment or review methods (05-03).
- Don't change `GitHub` (the interface).
- Don't turn a `jsonDecode` `FormatException` into `Failure.parse`: it still propagates as today (`_display` catches it separately).
