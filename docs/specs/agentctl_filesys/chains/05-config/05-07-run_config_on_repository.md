---
id: 05-07
title: "The run, the check gate and plan-check on the repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/src/commands/plan_check.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/lock_test.dart test/quick_gate_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(', '(Budgets|LadderConfig|AgentctlConfig|ForbidRule)\.load\(']
commit: "refactor(agentctl): run config, check gate and plan-check on ConfigRepository"
---
# 05-07 · The run, the check gate and plan-check on the repository

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/run_config|RunConfig]] · [[specs/agentctl_filesys/notes/trusted_root|TrustedRoot]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The chain run, the `check` gate and `plan-check` read config through the repository; the static shims lose their first callers.

## Do

- `entry.dart` `loadRunConfig(ws, root)`: `final config = ConfigRepository(p.join(root.dir, 'tool/agentctl/config.yaml'), files: ws.files);` and `(board: config.board().orThrow(), budgets: config.budgets().orThrow(), ladder: config.ladder().orThrow())`; the `Repo`'s `read: root.read` stays (templates, not config).
- `orchestrator_gates.dart`: `ConfigRepository(configPath ?? ctx.ws.abs('tool/agentctl/config.yaml'), files: ctx.ws.files).forbidGlobal().orThrow()` (the gate doesn't catch the `GateError` today either); the `'forbid_global unreadable: …'` branch stays on `exists`.
- `plan_check.dart`: `ConfigRepository(ws.abs('tool/agentctl/config.yaml'), files: ws.files)` for `forbidGlobal()` (folded into an issue as today) and `budgets()` (`.orThrow()` where `Budgets.load(ws)` was).
- `trusted_root_test.dart`'s `config.yaml` group keeps its cases; setup may build the repository.

## Don't

- Don't delete the shims yet (05-09): `agentctl.dart` and `briefs.dart` still call them.
