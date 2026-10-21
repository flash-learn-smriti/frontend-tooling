---
id: 04-02
title: "publishPlan passes its config"
packages: [tool/agentctl]
tdd: refactor
decisions: [D17, D18]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/feature.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/publish_plan_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'const SystemClock\(']
commit: "refactor(agentctl): publishPlan takes ConfigFiles and a clock"
---
# 04-02 · publishPlan passes its config

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/config_files|ConfigFiles]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

Every caller of `planIssues` now passes `config`, and `publishPlan` has no `data/` default left (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/orchestrator/feature.dart`, `publishPlan`: add `required ConfigFiles configFiles`; `Clock clock = const SystemClock()` becomes `required Clock clock`; its `planIssues(ws, plan)` call becomes `planIssues(ws, plan, config: configFiles.at(ws.abs('tool/agentctl/config.yaml')))`. Drop the `system_clock.dart` import if nothing else in the file uses it.
- `lib/agentctl.dart`, the `publish-plan` case: add `configFiles: GetIt.instance<ConfigFiles>()` (it already passes `clock: clock`).
- `test/publish_plan_test.dart`: each `publishPlan(` passes `configFiles: IoConfigFiles(ws.files)` and, where it relied on the default, `clock: const SystemClock()`.

## Don't

- Don't move `publishPlan` (06-04) or change what it commits, labels or links.
