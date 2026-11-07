---
id: 08-06
title: "Gate runner and Dependencies pass the git port; deps requires it"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D14]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/gates/gate_runner.dart
  - tool/agentctl/lib/src/chain/presentation/run/dependencies.dart
  - tool/agentctl/lib/src/commands/deps.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/deps_test.dart test/chain/presentation/run/dependencies_test.dart test/chain/presentation/gates/gate_runner_test.dart test/chain/presentation/gates/gate_runner_guards_test.dart"
forbid: ['\bprint\(', 'GetIt\.instance<GitRepositoryInterface>']
commit: "refactor(agentctl): deps requires the git port"
---
# 08-06 · Gate runner and Dependencies pass the git port; deps requires it

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

Every `pubspecProblems` and `deps` caller passes a port, so the raw `show` is gone (requirement 6).

## Do

- `gate_runner.dart` and `dependencies.dart`: a `required this.git` constructor field (`GitRepositoryInterface`), passed to `pubspecProblems` / `deps`.
- `deps.dart`: `git` required on both; delete the fallback.
- Regenerate the container ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Tests: `deps_test.dart`'s `pubspecProblems` and `deps` calls pass a `GitRepository` of the fixture (its `InfraRetry` given `clock: const SystemClock()`); `dependencies_test.dart`, `gate_runner_test.dart` and `gate_runner_guards_test.dart` constructions pass theirs.

## Don't

- Don't resolve the port with `GetIt.instance` inside these classes.
