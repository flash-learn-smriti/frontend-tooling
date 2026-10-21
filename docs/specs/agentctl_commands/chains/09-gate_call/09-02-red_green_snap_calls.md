---
id: 09-02
title: "Red, green and snap phases build GateCalls"
packages: [tool/agentctl]
tdd: refactor
decisions: [D6, D24]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/red_phase.dart
  - tool/agentctl/lib/src/chain/presentation/phases/green_phase.dart
  - tool/agentctl/lib/src/chain/presentation/phases/snap_phase.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/phases/red_phase_test.dart test/chain/presentation/phases/green_phase_test.dart test/chain/presentation/phases/snap_phase_test.dart test/chain/presentation/phases/step_pipeline_test.dart"
forbid: ['\bprint\(', '\[\s*''(red|green|snap)'',']
commit: "refactor(agentctl): red, green and snap ask for their gates with GateCall"
---
# 09-02 · Red, green and snap phases build GateCalls

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_call|GateCall]].

## Goal

The red, green and snap phases build their gate argv from `GateCall`; what reaches the sandbox is unchanged (A8).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (09-01 bumped it).
- `red_phase.dart`: `gate: GateCall.red(topic, s.id).toArgs()` in its `ladder.climb`.
- `green_phase.dart`: `gate: GateCall.green(topic, s.id).toArgs()`; the red-fix climb `gate: GateCall.red(topic, s.id, fix: true).toArgs()`.
- `snap_phase.dart`: `gateRunner.runGate(GateCall.snap(topic, s.id).toArgs())`.
- Import `gates/domain/entities/gate_call.dart` in each; the phase tests' `FakeGates.calls` assertions pass unedited.

## Don't

- Don't change `Ladder.climb`, `GateRunner.runGate` or a self-check string.
