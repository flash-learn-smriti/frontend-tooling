---
id: 04-01
title: "The interfaces by name: publish_plan, feature_finish, feature_start"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.4
decisions: [D16]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/publish_plan.dart
  - tool/agentctl/lib/src/feature/presentation/feature_finish.dart
  - tool/agentctl/lib/src/feature/presentation/feature_start.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/publish_plan_test.dart test/feature_finish_test.dart test/lifecycle_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): name the GitHub and board interfaces"
---
# 04-01 · The interfaces by name: publish_plan, feature_finish, feature_start

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_hub|GitHub]] · [[specs/agentctl_legacy/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_legacy/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

These files name the GitHub and board ports by their interfaces, so the typedefs can go (04-03).

## Do

- In each listed file, the type `GitHub` becomes `GitHubRepositoryInterface` and `Board` becomes `BoardRepositoryInterface`, importing `github/domain/repositories/git_hub_repository_interface.dart` / `board_repository_interface.dart` instead of `orchestrator/github.dart` / `orchestrator/board.dart` (keep any other symbol those imported, from its real file).
- Test helpers that name the typedefs for these files (`test/support/*`) follow, type names and imports only.

## Don't

- Don't change anything but the type names and the imports.
