---
id: 05-09
title: "Delete the Budgets, LadderConfig and AgentctlConfig shims"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/budgets.dart
  - tool/agentctl/lib/src/chain/domain/entities/ladder_config.dart
  - tool/agentctl/lib/src/chain/domain/entities/agentctl_config.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/config_test.dart test/chain/domain/entities/budgets_test.dart test/chain/domain/entities/ladder_config_test.dart test/chain/domain/entities/agentctl_config_test.dart"
forbid: ['\bprint\(', 'static .* load\(', 'ConfigReader', 'import ''(\.\./)+config\.dart''', 'import ''(\.\./)+workspace\.dart''']
commit: "refactor(agentctl): delete the config entity load shims"
---
# 05-09 · Delete the Budgets, LadderConfig and AgentctlConfig shims

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

Three config entities are pure domain files: no `Workspace`, no `ConfigReader`, no legacy import.

## Do

- Delete `static … load(Workspace ws, {ConfigReader? read})` from `budgets.dart`, `ladder_config.dart` and `agentctl_config.dart`, and the `workspace.dart`/`config.dart` imports they needed.
- `test/config_test.dart`, `test/trusted_root_test.dart` (its `AgentctlConfig.load(f.ws, read: root.read)` calls) and the three entity tests: a case that called the shim builds a `ConfigRepository(path)` on the same temp file and folds (`.orThrow()`), keeping its matcher; the `load … through the shim` cases keep their names and assert the same values through the repository.

## Don't

- Don't touch `ForbidRule.load` yet (05-10, with `ConfigReader`).
