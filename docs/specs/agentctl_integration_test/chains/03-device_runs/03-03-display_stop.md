---
id: 03-03
title: The virtual display stops Xvfb
packages: [tool/agentctl]
tdd: strict
decisions: [D13, D5, D22]
read: []
files:
  - tool/agentctl/lib/src/workspace/data/xvfb_display.dart
tests:
  - file: tool/agentctl/test/workspace/data/xvfb_display_stop_test.dart
    cases:
      - "stop sends SIGTERM and returns once Xvfb exits within the grace (D13)"
      - "stop sends SIGKILL when Xvfb has not exited after the grace (D13)"
      - "stop before start does nothing (D13)"
      - "the display of DeviceRuns.none throws DisplayUnavailable on start and its stop does nothing (D5)"
passes_at_red:
  - "stop before start does nothing (D13)"
  - "the display of DeviceRuns.none throws DisplayUnavailable on start and its stop does nothing (D5)"
exemplar: tool/agentctl/test/workspace/data/io_process_control_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/workspace/data/xvfb_display_stop_test.dart test/workspace/data/xvfb_display_test.dart"
forbid: ['\bprint\(', '\bsleep\(', 'IoShell\(']
commit: "feat(agentctl): the virtual display stops Xvfb"
---
# 03-03 · Display stop

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] · [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]].

## Goal

`XvfbDisplay.stop` ends the Xvfb that `start` launched, and `DeviceRuns.none` is pinned
([[specs/agentctl_integration_test/notes/d13_device_env|D13]], [[specs/agentctl_integration_test/notes/d5_agent_t|D5]]). Split from 03-02 for size ([[specs/agentctl_integration_test/notes/d22_probe_replan|D22]]).

## Do

- `xvfb_display.dart` `stop`: when `start` launched a process, `kill(ProcessSignal.sigterm)`, await its `exitCode` for
  at most `stopGrace`, then `kill(ProcessSignal.sigkill)` if it hasn't completed; forget the process either way, so a
  second `stop` does nothing. Before any `start`, `stop` returns at once.
- Tests start the display through 03-02's constructor with the same kind of fakes (`exists` set holding
  `/tmp/.X11-unix`, a `launch` that adds `/tmp/.X11-unix/X99`), `stopGrace: Duration(milliseconds: 20)`.
- Case 1's fake `Process` completes `exitCode` on SIGTERM: assert the recorded signals are exactly `[sigterm]`. Case 2's
  never completes on SIGTERM (only on SIGKILL): assert `[sigterm, sigkill]`.
- Case 3: a fresh `XvfbDisplay` whose `launch` would fail the test if called; `stop()` completes and nothing is recorded.
- Case 4: `DeviceRuns.none.display()` — `start()` throws `DisplayUnavailable` with reason `no display in this process`,
  and `stop()` completes.

## Don't

- Don't change `start` or its causes (03-02).
- Don't wait on `exitCode` without the grace bound; a stuck Xvfb must not hang a gate.
