---
id: 09-01
title: "plan-check's done steps through commitsOn"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.9
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/plan/presentation/plan_check.dart
  - tool/agentctl/lib/src/plan/presentation/commands/plan_check_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan/presentation/plan_check_test.dart test/plan_format2_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): plan-check reads its log through the git port"
---
# 09-01 · plan-check's done steps through commitsOn

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

`_doneSteps` reads the log with `commitsOn('HEAD')` (requirement 6).

## Do

- `plan_check.dart`: `planCheck(ws, git, topic, …)`; `_doneSteps` uses `git.commitsOn('HEAD')`, a Left giving `const {}`.
- `plan_check_command.dart` passes `GetIt.instance<GitRepositoryInterface>()`.
- Tests: `plan/presentation/plan_check_test.dart`, `plan_format2_test.dart` and `workflow_git_test.dart` pass a `GitRepository` of the fixture (its `InfraRetry` given `clock: const SystemClock()`).

## Don't

- Don't change an issue the plan check reports.
