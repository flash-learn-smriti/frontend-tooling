---
id: 07-07
title: "Entry points resolve the GitHub adapter"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D16, D10]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/lock_test.dart test/orchestrator_units_test.dart test/self_hosting_paths_test.dart test/trusted_root_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(', '\bGhCli\(', '\bGhBoard\(']
commit: "refactor(agentctl): resolve the GitHub adapter from the container"
---
# 07-07 · Entry points resolve the GitHub adapter

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_repo/notes/run_scope|run scope]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The entry points resolve [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] from the [[specs/agentctl_repo/notes/run_scope|run scope]] and build `BoardRepository` themselves, instead of `GhCli` and `GhBoard`.

## Do

- `entry.dart`: `RedactingGitHub(getIt<GitHubRepositoryInterface>(), secrets, ledger)`, and `BoardRepository(ws, config.board, retry: retry)` when the config has a board.
- `lib/agentctl.dart`: its `gh()` factory returns `getIt<GitHubRepositoryInterface>()`; the seven `GhBoard(...)` sites become `BoardRepository(ws, <their config>.board, retry: retry)` (each command loads its own config; an entry point may construct, D16).
- Tests keep passing `FakeGitHub`/`FakeBoard` where they did.

## Don't

- Don't delete `GhCli`/`GhBoard` yet (07-08).
- Don't register the board in the container.
