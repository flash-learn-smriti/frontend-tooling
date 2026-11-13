---
id: 11-07
title: "step-deps and deps pass a clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D23]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/step_deps.dart
  - tool/agentctl/lib/src/chain/presentation/commands/step_deps_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/deps_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/step_deps_test.dart test/deps_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): step-deps and deps pass a clock"
---
# 11-07 · step-deps and deps pass a clock

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Every `deps` caller passes a clock.

## Do

- `step_deps.dart`: `required Clock clock`, passed to `deps`.
- `step_deps_command.dart` and `deps_command.dart`: `clock: GetIt.instance<Clock>()`.
- `test/chain/presentation/step_deps_test.dart`: its call passes `clock:`.

## Don't

- Don't change the deps gate's JSON.
