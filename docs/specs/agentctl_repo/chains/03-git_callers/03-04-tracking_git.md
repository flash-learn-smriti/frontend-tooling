---
id: 03-04
title: "Milestones and tracking on the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/milestones.dart
  - tool/agentctl/lib/src/orchestrator/tracking.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/publish_milestone_test.dart test/tracking_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): milestones and tracking on the git repository"
---
# 03-04 · Milestones and tracking on the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`publishMilestone` and `ghSync` build no `Repo`; `doneSteps` reads through the git repository.

## Do

- `publishMilestone` and `ghSync` take `Repo repo` where they built `Repo(ws)`; `lib/agentctl.dart` passes one built as in 03-03.
- Every `repo.git.<x>(...)` in the two files (`doneSteps`, `publishMilestone`'s `branch()`, …) becomes `repo.gitRepository.<x>(...).orThrow()`; `ghSync`'s `Repo` keeps its `read`.
- Tests of these functions pass a `Repo` (setup only).

## Don't

- Don't change any GitHub or board call (04-06).
- Don't change `scheduleChains` or `tickSteps`.
