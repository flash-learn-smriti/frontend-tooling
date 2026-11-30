---
id: 03-05
title: Green runs device verify commands on the display
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D11, D14]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/device_tests.dart
  - tool/agentctl/lib/src/gates/presentation/green_gate.dart
stubs: |
  // lib/src/gates/domain/device_tests.dart
  Future<ProcResult> runVerifyCommand(Workspace ws, String command) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/gates/presentation/green_gate_test.dart
    cases:
      - "a -d linux verify command runs with the display env and the device file timeout (A9)"
      - "the display is stopped after a device verify command (A9)"
      - "a verify command without -d linux runs as before, with no display (A9)"
      - "green fails with display_unavailable when the display cannot start (D14)"
passes_at_red: ["a verify command without -d linux runs as before, with no display (A9)"]
exemplar: tool/agentctl/test/gates/presentation/green_gate_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/presentation/green_gate_test.dart test/gates/domain/device_tests_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): green runs device verify commands on the display"
---
# 03-05 · Green verify

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/device_run|device run]] ·
[[specs/agentctl_integration_test/notes/virtual_display|virtual display]].

## Goal

A `-d linux` verify command gets a display and the file timeout; a display that won't start fails green with
`display_unavailable` ([[specs/agentctl_integration_test/notes/a9_device_verify_run|A9]], [[specs/agentctl_integration_test/notes/d14_display_halts|D14]]).

## Do

- `device_tests.dart`: `runVerifyCommand` as the device run note says (`isDeviceCommand` from 02-03; `ws.bash` for
  every other command), stopping the display in a `finally`.
- `green_gate.dart`: the verify loop calls `runVerifyCommand` instead of `ctx.ws.bash`. Wrap the planned-test runs and
  the verify loop in one `on DisplayUnavailable catch (e)`: return `ok: false` with `data` key
  `'display_unavailable': [e.reason]` and summary `display unavailable: <reason>`.
- Tests extend the exemplar's `Workspace` with `devices:` and a fake display like 03-04's, written again in this file.

## Don't

- Don't skip a verify command that repeats a planned file ([[specs/agentctl_integration_test/notes/d11_green_twice|D11]]).
- Don't halt here; 03-07 makes the phase halt on the key.
