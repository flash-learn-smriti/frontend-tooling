---
id: 03-01
title: Device budgets in config.yaml and Budgets
packages: [tool/agentctl]
tdd: strict
version: 0.97.0
decisions: [D7, D19]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/budgets.dart
  - tool/agentctl/config.yaml
stubs: |
  // lib/src/chain/domain/entities/budgets.dart (not a tdd-stub: new fields and a named parameter)
  // in the Budgets factory:
  @Default(0) int deviceFileMinutes,
  @Default(0) int deviceGateMinutes,
  // and
  Duration gateTimeout(String name, {bool device = false});
tests:
  - file: tool/agentctl/test/chain/domain/entities/budgets_test.dart
    cases:
      - "parseBudgets reads device_file_minutes and device_gate_minutes (A15)"
      - "a budgets map without the device keys reads 30 and 75 (A15)"
      - "config.yaml sets device_file_minutes 30 and device_gate_minutes 75 (A15)"
      - "gateTimeout of a step gate with device is device_gate_minutes (A15)"
      - "gateTimeout of a step gate without device is still step_gate_minutes (A15)"
      - "gateTimeout of chain-gate with device is still workspace_gate_minutes (A15)"
passes_at_red:
  - "gateTimeout of a step gate without device is still step_gate_minutes (A15)"
  - "gateTimeout of chain-gate with device is still workspace_gate_minutes (A15)"
exemplar: tool/agentctl/test/chain/domain/entities/budgets_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/domain/entities/budgets_test.dart test/config_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): device budgets"
---
# 03-01 · Device budgets

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/device_budgets|device budgets]].

## Goal

The two device budgets exist, parse and pick the gate timeout ([[specs/agentctl_integration_test/notes/a15_gate_budget|A15]]).

## Do

- `budgets.dart`: `@Default(30) int deviceFileMinutes` and `@Default(75) int deviceGateMinutes` (the test-writer stubs
  them at 0); `parseBudgets` reads `device_file_minutes` and `device_gate_minutes` like the other minute keys;
  `gateTimeout(name, {device = false})` returns `deviceGateMinutes` when `device` and `name` is not in
  `workspaceGates`, else as today.
- `config.yaml` `budgets:`: add `device_file_minutes: 30` and `device_gate_minutes: 75` after `step_gate_minutes`,
  each with a one-line comment.
- Regenerate the freezed part of `budgets.dart` with `dart run tool/agentctl/bin/gen.dart tool/agentctl` and commit it.
- The config case reads the real file, `parseBudgets(loadYaml(File('config.yaml').readAsStringSync())['budgets'])` (the
  exemplar's `_committed` is a hand-kept copy; leave it alone).

## Don't

- Don't change any caller of `gateTimeout`; 05-02 does.
- Don't change `step_gate_minutes` or `workspace_gate_minutes`.
