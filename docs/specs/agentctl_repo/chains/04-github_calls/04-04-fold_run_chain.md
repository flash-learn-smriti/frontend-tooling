---
id: 04-04
title: "Fold the chain run's GitHub calls"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D9]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/orchestrator_units_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): fold the chain run's GitHub calls"
---
# 04-04 · Fold the chain run's GitHub calls

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/chain_run|ChainRun]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

Every `GitHub` and `Board` call in `run_chain.dart` already reads `await x.call(...).orThrow()`, so it keeps compiling when the interfaces flip in chain 05 ([[specs/agentctl_repo/notes/additive_migration|additive migration]]).

## Do

- Import `core/failure_bridge.dart`; write every `github.<m>(...)`, `gh.<m>(...)` and `board?.<m>(...)` call as `<receiver>.<m>(...).orThrow()` (null-aware calls keep their `?.`).
- Behaviour is unchanged today: the passthrough returns the same future.
- No other edit: parameter and field types stay `GitHub` and `Board`.

## Don't

- Don't change a parameter type or a caught exception type.
- Don't fold a call that isn't on a `GitHub` or `Board` receiver.
