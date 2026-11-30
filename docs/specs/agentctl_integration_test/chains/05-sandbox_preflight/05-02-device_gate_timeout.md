---
id: 05-02
title: Step gates of a device step get device_gate_minutes
packages: [tool/agentctl]
tdd: strict
decisions: [D7]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/gates/gate_runner.dart
  - tool/agentctl/lib/src/gates/domain/gates.dart
stubs: |
  // lib/src/gates/domain/gates.dart (not a tdd-stub: a new named parameter on the interface and SandboxedGates)
  Future<…> run(List<String> args, {bool device = false});
tests:
  - file: tool/agentctl/test/chain/presentation/gates/device_gate_timeout_test.dart
    cases:
      - "a step gate of a step with an integration file is run with device true (A15)"
      - "a step gate of a step without one is run with device false (A15)"
      - "a gate key that names no step is run with device false (A15)"
      - "SandboxedGates times a device step gate at device_gate_minutes and others at step_gate_minutes (A15)"
      - "SandboxedGates keeps workspace_gate_minutes for chain-gate even with device (A15)"
passes_at_red:
  - "a step gate of a step without one is run with device false (A15)"
  - "a gate key that names no step is run with device false (A15)"
  - "SandboxedGates keeps workspace_gate_minutes for chain-gate even with device (A15)"
exemplar: tool/agentctl/test/chain/presentation/gates/gate_runner_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/presentation/gates/device_gate_timeout_test.dart test/chain/presentation/gates/gate_runner_test.dart test/chain/presentation/gates/gate_runner_guards_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): device steps get the device gate budget"
---
# 05-02 · Device gate timeout

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/device_budgets|device budgets]] ·
[[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].

## Goal

The watchdog of every step gate of a step with an integration file is `device_gate_minutes`
([[specs/agentctl_integration_test/notes/a15_gate_budget|A15]]).

## Do

- `gates.dart`: the `Gates` interface's `run` gains `{bool device = false}` (keep its return type); `SandboxedGates.run`
  passes it to `budgets.gateTimeout(args.first, device: device)`.
- `gate_runner.dart` `_gateOnce`: `device` is true when the step named by `key.split('/').first` (looked up in the run's
  plan) has a test file with `isIntegrationTest`; false when no step matches. Pass it to `gates.run` and to its own
  `gateTimeout` call.
- Test-writer: `FakeGates` and `CheckGates` in `test/support/chain_run_harness.dart` take the new parameter and record
  each call's `device`. Gate-runner cases use the exemplar's `FakeGates` setup and assert the recorded flag; the
  `SandboxedGates` cases use a fake `SandboxLauncher` recording its `timeout`, as `supervision_test.dart` does, with
  `Budgets(stepGateMinutes: 40, deviceGateMinutes: 75, workspaceGateMinutes: 45)`.

## Don't

- Don't change `device_file_minutes` handling; that lives in the gate binary (03-08).
