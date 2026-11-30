---
tags:
  - spec-note
topic: agentctl_integration_test
kind: component
---
# Virtual display

The X display a [[specs/agentctl_integration_test/notes/device_run|device run]] needs, started by agentctl itself only around that run ([[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]]).

Where it lives:

- `tool/agentctl/lib/src/workspace/domain/virtual_display.dart` — the port and its values:
  - `abstract interface class VirtualDisplay { Future<Map<String, String>> start(); Future<void> stop(); }` — `start` returns the env to add to the device command, or throws `DisplayUnavailable`; `stop` is a no-op when nothing runs.
  - [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]], the exception `start` throws.
  - `class DeviceRuns { const DeviceRuns({required this.display, this.fileTimeout = const Duration(minutes: 30)}); final VirtualDisplay Function() display; final Duration fileTimeout; static const none = DeviceRuns(display: noDisplay); }` — the public `noDisplay()` returns a display whose `start` throws `DisplayUnavailable('no display in this process')`.
- `tool/agentctl/lib/src/workspace/data/xvfb_display.dart` — `class XvfbDisplay implements VirtualDisplay`:
  - `XvfbDisplay({required Future<Process> Function(String exe, List<String> args, Map<String, String> env) launch, required bool Function(String path) exists, required Future<void> Function(String dir) makeSocketDir, Duration wait = const Duration(seconds: 10), Duration poll = const Duration(milliseconds: 100), Duration stopGrace = const Duration(seconds: 2)})`, and `XvfbDisplay.io()` wiring `(exe, args, env) => Process.start(exe, args, environment: env)` (the parent env is kept), `(path) => FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound` (true for the socket and the directory alike) and a `makeSocketDir` that runs `mkdir -m 1777 -p <dir>` with `Process.run` and throws `StateError(<stderr>)` on a non-zero exit.
  - `start`, in order ([[specs/agentctl_integration_test/notes/d13_device_env|D13]], [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20]]):
    1. when `exists('/tmp/.X11-unix')` is false, `makeSocketDir('/tmp/.X11-unix')` (the gate sandbox's `/tmp` is a fresh tmpfs and a non-root Xvfb won't create it — [[specs/agentctl_integration_test/notes/probe_findings|P1]]);
    2. the first `n` from 99 with no `/tmp/.X11-unix/X<n>`;
    3. `launch('Xvfb', [':<n>', '-screen', '0', '1920x1080x24', '-nolisten', 'tcp'], env)` where `env` is `{'__EGL_VENDOR_LIBRARY_FILENAMES': '/usr/share/glvnd/egl_vendor.d/50_mesa.json'}` when `exists` of that path, else `{}` (with `nvidia-utils` installed and `/dev/dri` hidden, glvnd's NVIDIA vendor crashes Xvfb — P1);
    4. polls `exists('/tmp/.X11-unix/X<n>')` every `poll` up to `wait`; returns `{'DISPLAY': ':<n>', 'GDK_BACKEND': 'x11', 'NO_AT_BRIDGE': '1'}`.
  - Each way it can fail throws `DisplayUnavailable('Xvfb did not start (<cause>); run mise run doctor')`, after `kill(ProcessSignal.sigkill)` of the launched process if there is one. The causes, exactly: `cannot create /tmp/.X11-unix: <error>` (step 1 threw; nothing is launched), `<error>` of the launch (`ProcessException`), and `no /tmp/.X11-unix/X<n> after <wait.inMilliseconds> ms`. The last is also how the Claude agent sandbox fails: its Xvfb stays alive silently with no socket (P6).
  - `stop`: SIGTERM, then SIGKILL if Xvfb hasn't exited within `stopGrace` (2 s); Xvfb's stdout and stderr are drained from launch.
- `Workspace` gains `final DeviceRuns devices` (named, default `DeviceRuns.none`). `lib/agentctl.dart` builds the gate binary's `Workspace` with `DeviceRuns(display: XvfbDisplay.io, fileTimeout: Duration(minutes: budgets.deviceFileMinutes))`.

## Decisions

[[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]], [[specs/agentctl_integration_test/notes/d13_device_env|D13]], [[specs/agentctl_integration_test/notes/d14_display_halts|D14]], [[specs/agentctl_integration_test/notes/d5_agent_t|D5]], [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20]]
