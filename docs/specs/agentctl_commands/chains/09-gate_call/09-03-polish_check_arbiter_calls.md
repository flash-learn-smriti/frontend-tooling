---
id: 09-03
title: "Polish, check and the arbiter build GateCalls"
packages: [tool/agentctl]
tdd: refactor
decisions: [D6, D24]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/polish_phase.dart
  - tool/agentctl/lib/src/chain/presentation/phases/check_phase.dart
  - tool/agentctl/lib/src/chain/presentation/agents/arbiter.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/phases/polish_phase_test.dart test/chain/presentation/phases/check_phase_test.dart test/chain/presentation/phases/green_phase_test.dart test/chain/presentation/chain_run_test.dart"
forbid: ['\bprint\(', '\[\s*''(polish|check|t)'',']
commit: "refactor(agentctl): polish, check and the arbiter ask for their gates with GateCall"
---
# 09-03 · Polish, check and the arbiter build GateCalls

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_call|GateCall]].

## Goal

The polish and check phases and the arbiter build their gate argv from `GateCall`; what reaches the sandbox is unchanged (A8).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `polish_phase.dart`: `final verify = GateCall.polish(topic, s.id, verify: true).toArgs();` and the first run's `GateCall.polish(topic, s.id, thenVerify: true).toArgs()`.
- `check_phase.dart`: `final gate = GateCall.check(topic, s.id, config: selfHosting ? p.join(paths.binDir, 'config.yaml') : null).toArgs();`.
- `arbiter.dart`: `gateRunner.runGate(GateCall.tests(owned.contains(named) ? [named] : owned).toArgs(), key: …)`.
- Import `gates/domain/entities/gate_call.dart` in each; the existing `FakeGates.calls` assertions pass unedited.

## Don't

- Don't change a self-check string or a ledger key.
