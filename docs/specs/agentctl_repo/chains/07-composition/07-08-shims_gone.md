---
id: 07-08
title: "Delete the GhCli and GhBoard shims and the killGroup forwarder"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D15]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/github.dart
  - tool/agentctl/lib/src/orchestrator/board.dart
  - tool/agentctl/lib/src/orchestrator/supervisor.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/feature_finish_test.dart test/publish_plan_test.dart test/secrets_test.dart test/stack_test.dart"
forbid: ['\bprint\(', '\bGhCli\b', '\bGhBoard\b']
commit: "refactor(agentctl): delete the GhCli and GhBoard shims"
---
# 07-08 · Delete the GhCli and GhBoard shims and the killGroup forwarder

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/gh_cli|GhCli]] · [[specs/agentctl_repo/notes/gh_board|GhBoard]] · [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`GhCli`, `GhBoard` and the top-level `killGroup` forwarder are gone.

## Do

- Delete `GhCli` and `GhBoard`; `github.dart` and `board.dart` keep the `typedef`s, `workflowLabels`, the constants and the `export`s.
- Delete the top-level `killGroup` forwarder in `supervisor.dart` (nothing calls it since 06-07).
- `test/github_cli_test.dart` and `test/board_test.dart` build `GitHubRepository(...)`/`BoardRepository(...)` inside their throwing helpers (setup only).

## Don't

- Don't delete the `GitHub`/`Board` typedefs (D8).
