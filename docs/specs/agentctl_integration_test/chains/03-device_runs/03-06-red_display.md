---
id: 03-06
title: Red reports a display that cannot start
packages: [tool/agentctl]
tdd: strict
decisions: [D14, D18]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/red_gate.dart
tests:
  - file: tool/agentctl/test/gates/presentation/red_gate_test.dart
    cases:
      - "red fails with display_unavailable when the display cannot start (D14)"
      - "a characterize step whose display cannot start reports display_unavailable, not characterize_failing (D14)"
      - "a strict step's integration case that fails on an expect counts as failing for the right reason (A7)"
passes_at_red: ["a strict step's integration case that fails on an expect counts as failing for the right reason (A7)"]
exemplar: tool/agentctl/test/gates/presentation/green_gate_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/presentation/red_gate_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): red reports a display that cannot start"
---
# 03-06 · Red display

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/device_run|device run]] · [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]]
[[specs/agentctl_integration_test/notes/virtual_display|virtual display]].

## Goal

Red turns a `DisplayUnavailable` into a verdict, never a crash ([[specs/agentctl_integration_test/notes/d14_display_halts|D14]]).

## Do

- `red_gate.dart`: catch `DisplayUnavailable` around the `runFlutterTests` loop; return `GateResult('red', ok: false, …)`
  with `data` `{'display_unavailable': [e.reason]}` only (no `characterize_failing` key) and summary
  `display unavailable: <reason>`.
- Tests use the `Fixture.create` setup `red_gate_test.dart` already has (it seeds `packages/demo`), adding `devices:` with a
  fake display (throwing `DisplayUnavailable('Xvfb did not start (x); run mise run doctor')`, or returning the env of
  03-04) and the integration test file `packages/demo/integration_test/a_test.dart` in the plan.
- `FlutterShell` (`test/support/flutter_shell.dart`) answers with suite path `test/answer_01_01_test.dart`; give it an
  optional `suitePath` parameter (default unchanged) and pass `integration_test/a_test.dart`, or the planned cases read
  as not found.

## Don't

- Don't change the stub, reason or characterize classification.
- Don't catch it in `check_gate.dart`; a check crash already halts as `broken`.
