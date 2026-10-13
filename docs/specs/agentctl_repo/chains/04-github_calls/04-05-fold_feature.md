---
id: 04-05
title: "Fold the feature lifecycle's GitHub calls"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D9]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/feature.dart
  - tool/agentctl/lib/src/orchestrator/lifecycle.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature_finish_test.dart test/lifecycle_test.dart test/publish_plan_test.dart test/restack_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): fold the feature lifecycle's GitHub calls"
---
# 04-05 · Fold the feature lifecycle's GitHub calls

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

Every `GitHub` and `Board` call in `feature.dart`, `lifecycle.dart` already reads `await x.call(...).orThrow()`, so it keeps compiling when the interfaces flip in chain 05 ([[specs/agentctl_repo/notes/additive_migration|additive migration]]).

## Do

- Import `core/failure_bridge.dart`; write every `github.<m>(...)`, `gh.<m>(...)` and `board?.<m>(...)` call as `<receiver>.<m>(...).orThrow()` (null-aware calls keep their `?.`).
- Behaviour is unchanged today: the passthrough returns the same future.
- No other edit: parameter and field types stay `GitHub` and `Board`.

## Don't

- Don't change a parameter type or a caught exception type.
- Don't fold a call that isn't on a `GitHub` or `Board` receiver.
