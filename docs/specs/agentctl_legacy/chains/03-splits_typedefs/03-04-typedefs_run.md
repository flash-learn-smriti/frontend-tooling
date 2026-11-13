---
id: 03-04
title: "The interfaces by name: run_context, run_access, chain_run_scope"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/run_context.dart
  - tool/agentctl/lib/src/chain/presentation/run/run_access.dart
  - tool/agentctl/lib/src/chain/presentation/run/chain_run_scope.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/di/run_scope_test.dart test/chain/presentation/chain_run_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): name the GitHub and board interfaces"
---
# 03-04 · The interfaces by name: run_context, run_access, chain_run_scope

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_hub|GitHub]] · [[specs/agentctl_legacy/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_legacy/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

These files name the GitHub and board ports by their interfaces, so the typedefs can go (04-03).

## Do

- In each listed file, the type `GitHub` becomes `GitHubRepositoryInterface` and `Board` becomes `BoardRepositoryInterface`, importing `github/domain/repositories/git_hub_repository_interface.dart` / `board_repository_interface.dart` instead of `orchestrator/github.dart` / `orchestrator/board.dart` (keep any other symbol those imported, from its real file).
- Test helpers that name the typedefs for these files (`test/support/*`) follow, type names and imports only.
- Regenerate ([[specs/agentctl_legacy/notes/move_rules|move rules]]).

## Don't

- Don't change anything but the type names and the imports.
