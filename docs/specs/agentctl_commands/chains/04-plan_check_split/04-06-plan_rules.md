---
id: 04-06
title: "Plan rules and plan-check; plan_check.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D16, D17, D18, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/plan_rules.dart
  - tool/agentctl/lib/src/plan/presentation/plan_check.dart
  - tool/agentctl/lib/src/commands/plan_check.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan_format2_test.dart test/orchestrator_units_test.dart test/workflow_git_test.dart test/publish_plan_test.dart test/chain/presentation/run/preflight_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'ConfigRepository\(', '\bplanConfig\b']
commit: "refactor(agentctl): plan rules into plan/domain, plan-check into plan/presentation"
---
# 04-06 · Plan rules and plan-check; plan_check.dart deleted

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/config_files|ConfigFiles]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`planIssues` lives in `plan/domain/plan_rules.dart` without a `data/` default, `planCheck` in `plan/presentation/plan_check.dart`, and `lib/src/commands/plan_check.dart` no longer exists (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/plan/domain/plan_rules.dart`: `planIssues` and `runnerIssues`, with `planIssues(Workspace ws, Plan plan, {Budgets? budgets, required ConfigRepositoryInterface config})` — delete the `config ??= planConfig(ws)` line; the rest of the body is unchanged.
- `lib/src/plan/presentation/plan_check.dart`: `planCheck`, body unchanged.
- Delete `lib/src/commands/plan_check.dart`; `planConfig` goes with it (its last callers moved to `ConfigFiles` in 04-01 and 04-02).
- Repoint `preflight.dart`, `feature.dart` and `lib/agentctl.dart` (import-only: all three already pass `config` or `configFiles`). Tests calling `planIssues(` without `config:` pass `config: ConfigRepository(ws.abs('tool/agentctl/config.yaml'), files: ws.files)`, which is what `planConfig` gave.

## Don't

- Don't give `config` a default or read config anywhere in `plan/domain/`.
