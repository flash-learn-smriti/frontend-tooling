---
id: 03-02
title: The virtual display starts Xvfb on demand
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D13, D14, D20]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/virtual_display.dart
  - tool/agentctl/lib/src/workspace/data/xvfb_display.dart
stubs: |
  // lib/src/workspace/domain/virtual_display.dart
  abstract interface class VirtualDisplay {
    Future<Map<String, String>> start();
    Future<void> stop();
  }
  class DisplayUnavailable implements Exception {
    DisplayUnavailable(this.reason);
    final String reason;
    @override
    String toString() => throw UnimplementedError('tdd-stub');
  }
  class DeviceRuns {
    const DeviceRuns({required this.display, this.fileTimeout = const Duration(minutes: 30)});
    final VirtualDisplay Function() display;
    final Duration fileTimeout;
    static const none = DeviceRuns(display: noDisplay);
  }
  VirtualDisplay noDisplay() => throw UnimplementedError('tdd-stub');
  // lib/src/workspace/data/xvfb_display.dart
  class XvfbDisplay implements VirtualDisplay {
    XvfbDisplay({required Future<Process> Function(String exe, List<String> args, Map<String, String> env) launch, required bool Function(String path) exists, required Future<void> Function(String dir) makeSocketDir, Duration wait = const Duration(seconds: 10), Duration poll = const Duration(milliseconds: 100), Duration stopGrace = const Duration(seconds: 2)});
    factory XvfbDisplay.io() => throw UnimplementedError('tdd-stub');
    @override
    Future<Map<String, String>> start() => throw UnimplementedError('tdd-stub');
    @override
    Future<void> stop() async {} // a no-op until 03-03
  }
tests:
  - file: tool/agentctl/test/workspace/data/xvfb_display_test.dart
    cases:
      - "creates /tmp/.X11-unix when it is missing, launches Xvfb on :99 and returns DISPLAY, GDK_BACKEND and NO_AT_BRIDGE once the socket exists (A6)"
      - "picks :100 and creates no socket dir when /tmp/.X11-unix/X99 already exists (A6)"
      - "sets __EGL_VENDOR_LIBRARY_FILENAMES to Mesa's 50_mesa.json in Xvfb's env when that file exists (A6)"
      - "throws DisplayUnavailable naming Xvfb and mise run doctor when Xvfb cannot launch (A6)"
      - "throws DisplayUnavailable and launches nothing when /tmp/.X11-unix cannot be created (A6)"
      - "throws DisplayUnavailable and kills Xvfb when the socket has not appeared in time (A6)"
exemplar: tool/agentctl/test/workspace/data/io_process_control_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/workspace/data/xvfb_display_test.dart test/structure_test.dart test/test_layers_test.dart"
forbid: ['\bprint\(', '\bsleep\(', 'IoShell\(']
commit: "feat(agentctl): a virtual display for device runs"
---
# 03-02 · Virtual display

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] · [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]] ·
[[specs/agentctl_integration_test/notes/probe_findings|probe findings]].

## Goal

`XvfbDisplay.start` prepares and starts Xvfb exactly as the virtual display note says
([[specs/agentctl_integration_test/notes/a6_display_start|A6]], [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20]]).

## Do

- `virtual_display.dart`: the port, `DisplayUnavailable` (`toString()` → `display unavailable: <reason>`), `DeviceRuns`
  and `noDisplay` (a display whose `start` throws `DisplayUnavailable('no display in this process')` and whose `stop`
  does nothing; 03-03 pins it).
- `xvfb_display.dart`: `XvfbDisplay.start` and `XvfbDisplay.io()` as the note says — steps 1–4 of `start` in that order,
  the three failure causes word for word, launch args exactly `[':<n>', '-screen', '0', '1920x1080x24', '-nolisten', 'tcp']`
  with executable `Xvfb`. Drain Xvfb's `stdout` and `stderr` (`.drain<void>()`) right after launch. Keep the launched
  `Process` in a field, which the socket-timeout path kills with `kill(ProcessSignal.sigkill)` (03-03's `stop` reuses
  it); leave `stop` the no-op of the stubs.
- Tests drive `launch`, `exists` and `makeSocketDir` by hand: `exists` backed by a `Set<String>` the test or the fake
  `launch` fills (it adds `/tmp/.X11-unix/X<n>` for the socket cases); `launch` records `exe`, `args` and `env` and returns
  a fake `Process` (`class _FakeProcess extends Fake implements Process` with empty `stdout`/`stderr` streams, recording
  `kill` signals, `exitCode` completing on kill); `makeSocketDir` records its `dir` or throws `StateError('read-only')`.
- Expected values: case 1 starts with an empty set (so no `50_mesa.json`) and asserts `makeSocketDir('/tmp/.X11-unix')`
  ran before `launch`, launch `env` is `{}`, and the returned map; case 2's set holds `/tmp/.X11-unix` and its `X99`;
  case 3's set also holds `/usr/share/glvnd/egl_vendor.d/50_mesa.json`; the failure cases assert `reason` starts
  `Xvfb did not start (` and ends `); run mise run doctor` (case 4 also asserts `toString()` is
  `display unavailable: <reason>`), and case 5's contains `cannot create /tmp/.X11-unix: `.
- Case 4's `launch` throws `ProcessException('Xvfb', [], 'No such file or directory')`. Case 6 uses
  `wait: Duration(milliseconds: 50)`, `poll: Duration(milliseconds: 5)`, never adds the socket, and asserts the fake's recorded signals are exactly
  `[ProcessSignal.sigkill]` and the cause `no /tmp/.X11-unix/X99 after 50 ms`.

## Don't

- Don't use `Shell` or `IoShell` for Xvfb (it waits for exit); the injected `launch` is the only process call.
- Don't set the EGL variable when `50_mesa.json` is absent, and don't set it in the env of anything but Xvfb.
- Don't implement `stop` (03-03), and don't wire the display into `Workspace` or any gate (03-04, 03-08).
