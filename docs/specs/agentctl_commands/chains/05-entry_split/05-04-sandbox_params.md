---
id: 05-04
title: "Sandbox layout and settings take their adapters"
packages: [tool/agentctl]
tdd: refactor
decisions: [D18, D23]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/commands/probe_context.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/probe_context_test.dart test/trusted_root_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): sandboxLayout and writeSettings take their adapters"
---
# 05-04 · Sandbox layout and settings take their adapters

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`sandboxLayout` and `writeSettings` have no `data/` default, so they can move into `agents/domain` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/orchestrator/entry.dart`: `sandboxLayout`'s `ProcessControl control = const IoProcessControl(SystemClock())` becomes `required ProcessControl control`; `writeSettings`' `FileStore files = const IoFileStore()` becomes `required FileStore files`. Each call in `entry.dart` that relied on a default passes exactly that value.
- `lib/agentctl.dart`, the `sandbox-settings` case: `sandboxLayout(ws, …, control: const IoProcessControl(SystemClock()))` if it relied on the default.
- `lib/src/commands/probe_context.dart`: its `sandboxLayout(` and `writeSettings(` calls pass what the defaults gave (or its own `files` where it already passed one).
- Tests calling either function without the argument pass the old default value.

## Don't

- Don't resolve the adapters from the container here: every caller passes exactly the old default, so no run changes.
- Don't move the functions yet (05-05).
