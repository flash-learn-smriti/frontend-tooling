---
id: 03-03
title: "chain_issue into feature/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D18]
read: []
files:
  - tool/agentctl/lib/src/feature/domain/chain_issue.dart
  - tool/agentctl/lib/src/feature/presentation/chain_issue.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/feature/presentation/chain_acceptance_test.dart test/publish_plan_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): chain issues into feature/domain"
---
# 03-03 · chain_issue into feature/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/git_hub|GitHub]] · [[specs/agentctl_legacy/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_legacy/notes/board_repository_interface|BoardRepositoryInterface]].

## Goal

`tracking.dart` can sit in `feature/domain` because what it uses of chain issues is domain code; the file names the GitHub port by its interface (D18).

## Do

- `git mv lib/src/feature/presentation/chain_issue.dart lib/src/feature/domain/chain_issue.dart`.
- In the moved file, the parameter type `GitHub` becomes `GitHubRepositoryInterface`, importing `github/domain/repositories/git_hub_repository_interface.dart` and `github/domain/entities/github_entities.dart` (for `Issue`) instead of `orchestrator/github.dart`; nothing else of the body changes.
- Repoint `feature/presentation/publish_plan.dart`, `orchestrator/tracking.dart` and the tests, imports only.

## Don't

- Don't rename a function or change an issue title.
