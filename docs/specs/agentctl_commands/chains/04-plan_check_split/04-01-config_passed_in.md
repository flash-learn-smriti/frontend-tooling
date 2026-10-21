---
id: 04-01
title: "Plan checks take their config"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D17, D18, D22]
read: []
files:
  - tool/agentctl/lib/src/commands/plan_check.dart
  - tool/agentctl/lib/src/chain/presentation/run/preflight.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan_format2_test.dart test/workflow_git_test.dart test/chain/presentation/run/preflight_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): plan-check and preflight read config through ConfigFiles"
---
# 04-01 · Plan checks take their config

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/config_files|ConfigFiles]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`planCheck` and `Preflight` hand `planIssues` a config read through `ConfigFiles`, so the plan rules can later live in a domain layer (A1, A10).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.69.0` → `0.70.0` (this chain's only bump).
- `lib/src/commands/plan_check.dart`: `planIssues`' `config` parameter becomes `ConfigRepositoryInterface? config` (its `config ??= planConfig(ws)` stays until 04-06); `planCheck(Workspace ws, String topic, {required ConfigFiles configFiles})` reads `configFiles.at(ws.abs('tool/agentctl/config.yaml'))` where it called `planConfig(ws)`.
- `lib/src/chain/presentation/run/preflight.dart`: `Preflight` takes `required this.configFiles` (`ConfigFiles`) and its `planIssues(ws, plan, budgets: budgets)` call adds `config: configFiles.at(ws.abs('tool/agentctl/config.yaml'))`; commit the regenerated `lib/src/core/di/injection.config.dart`.
- `lib/agentctl.dart`, the `plan-check` case: `planCheck(ws, arg(0, 'topic'), configFiles: GetIt.instance<ConfigFiles>())`.
- Tests calling `planCheck(` pass `configFiles: IoConfigFiles(ws.files)`; tests constructing `Preflight(` directly pass the same.

## Don't

- Don't change which file is read: always the workspace's `tool/agentctl/config.yaml`, as `planConfig` read it.
- Don't move any plan rule here.
