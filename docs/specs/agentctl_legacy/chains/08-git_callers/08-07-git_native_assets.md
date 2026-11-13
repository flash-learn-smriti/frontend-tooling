---
id: 08-07
title: "Native assets find the main checkout through the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/native_assets.dart
  - tool/agentctl/lib/src/commands/deps.dart
  - tool/agentctl/lib/src/feature/presentation/feature_start.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/deps_test.dart test/lifecycle_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): native assets through the git port"
---
# 08-07 · Native assets find the main checkout through the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`mainCheckouts` asks `mainWorktree()`, `commonDir()` and `configValue('core.worktree')` (requirement 6).

## Do

- `native_assets.dart`: `seedNativeAssets(ws, git, …)` and `mainCheckouts(ws, git)`; each answer read tolerantly (`getOrElse` to `null` or `''`), as today's ignored exit codes were.
- `deps.dart` passes its `git`; `feature_start.dart` passes `wtRepo.gitRepository`.

## Don't

- Don't change the order of the candidate paths.
