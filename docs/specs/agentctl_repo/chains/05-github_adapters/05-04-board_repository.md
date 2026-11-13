---
id: 05-04
title: "BoardRepository adapter"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D11]
read: []
files:
  - tool/agentctl/lib/src/github/data/repositories/board_repository.dart
  - tool/agentctl/lib/src/orchestrator/board.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/board_test.dart test/feature_run_test.dart test/lifecycle_test.dart test/publish_milestone_test.dart test/publish_plan_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): BoardRepository from GhBoard"
---
# 05-04 · BoardRepository adapter

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_repo/notes/gh_board|GhBoard]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`BoardRepository` implements [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]]; `GhBoard` forwards to it.

## Do

- Move `GhBoard`'s GraphQL and REST logic into `BoardRepository(Workspace ws, BoardConfig config, {InfraRetry? retry}) implements BoardRepositoryInterface`, through `ghCommand`, returning `Either` with today's texts; a null `retry` means no retry, as today.
- `GhBoard` keeps its constructor and forwards each `Board` method with `.orThrow()`.
- No container annotation: the board config is loaded per command, so the entry points build it (D16).

## Don't

- Don't change `Board` (the interface) or `FakeBoard` (05-06).
