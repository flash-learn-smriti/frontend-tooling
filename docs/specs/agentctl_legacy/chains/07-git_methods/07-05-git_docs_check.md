---
id: 07-05
title: "docs-check lists through the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D19]
read: []
files:
  - tool/agentctl/lib/src/commands/docs_check.dart
  - tool/agentctl/lib/src/gates/presentation/workspace_gate.dart
  - tool/agentctl/lib/src/gates/presentation/commands/docs_check_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/docs_check_test.dart test/workspace_gate_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): docs-check lists through the git port"
---
# 07-05 · docs-check lists through the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

`docsCheck`'s stale-path check lists with `listFiles([])` (D19).

## Do

- `docs_check.dart`: `docsCheck(Workspace ws, GitRepositoryInterface git, …)`; `_checkStalePaths` uses `await git.listFiles(const [])`, an empty list on a Left (today's exit code was ignored).
- `workspace_gate.dart` passes its `git`; `docs_check_command.dart` passes `GetIt.instance<GitRepositoryInterface>()`.
- `test/docs_check_test.dart`: its calls pass a `GitRepository` of the fixture (its `InfraRetry` given `clock: const SystemClock()`).

## Don't

- Don't change an issue's text.
