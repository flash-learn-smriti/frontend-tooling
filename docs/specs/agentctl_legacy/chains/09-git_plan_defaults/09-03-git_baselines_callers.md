---
id: 09-03
title: "Preflight, the plan checker and publish-plan pass the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/preflight.dart
  - tool/agentctl/lib/src/chain/presentation/run/plan_checker.dart
  - tool/agentctl/lib/src/feature/presentation/publish_plan.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/plan_checker_test.dart test/publish_plan_test.dart test/chain/presentation/run/preflight_halt_memory_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): plan checks pass the git port"
---
# 09-03 · Preflight, the plan checker and publish-plan pass the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Every `planIssuesAtBase` caller passes a port.

## Do

- `preflight.dart` passes its `git` field; `plan_checker.dart` gets a `required this.git` field and passes it; `publish_plan.dart` passes `repoFor(ws).gitRepository`.
- Regenerate the container ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Tests: `plan_checker_test.dart`'s construction passes its mock; `test/support/preflight_unit.dart` stubs `mergeBase` and `showFile` on its `MockGitRepositoryInterface` for format 3 plans.

## Don't

- Don't touch `preflight.dart` beyond the argument: it is near the line cap.
