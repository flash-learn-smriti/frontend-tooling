---
id: 03-06
title: "StepContext gets the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19]
read: []
files:
  - tool/agentctl/lib/src/step_context.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/check_gate_test.dart test/orchestrator_units_test.dart test/polish_test.dart test/red_gate_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): stepContext gets the git repository"
---
# 03-06 · StepContext gets the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`StepContext` builds no `Git`; the gates get the run scope's git repository through it.

## Do

- `StepContext.load(ws, topic, step, {required GitRepositoryInterface git})` stores it as `final GitRepositoryInterface gitRepository`; `StepContext`'s own methods (`redCommit`, `base`, `touchedTests`, …) call it with `.orThrow()`.
- Keep the `git` field for the gates that still use it, built as `Git(ws, repository: gitRepository)` (removed in 03-10).
- `lib/agentctl.dart` passes `getIt<GitRepositoryInterface>()`; tests calling `StepContext.load` pass a `GitRepository` (setup only).

## Don't

- Don't change the gates (`green`, `red`, `snap`, `polish`, `check`) in this step.
