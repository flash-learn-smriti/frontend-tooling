---
tags:
  - spec-note
topic: agentctl_integration_test
kind: rule
---
# Probe findings

What step 01-01's manual probe must answer before chains 03–05 run. The probe fills in the **Result** column, by hand, in this note; a "no" in any row means re-planning the steps that cite it.

| # | Question | Steps relying on it | Result |
| --- | --- | --- | --- |
| P1 | `Xvfb :99 -screen 0 1920x1080x24 -nolisten tcp` starts inside `run.sh` (`--unshare-net`, tmpfs `/tmp`, `--dev /dev`) and creates `/tmp/.X11-unix/X99`; no write to `/var/lib/xkb` fails it | 03-02 | **no** as written: Xvfb (non-root) won't create `/tmp/.X11-unix` in the tmpfs `/tmp`, so `mkdir -m 1777 /tmp/.X11-unix` first; on this AMD host with `nvidia-utils` installed (a hyprland dependency), glvnd tries its `10_nvidia.json` EGL vendor first and, with `--dev /dev` hiding `/dev/dri`, Xvfb segfaults in `libnvidia-egl-gbm` (outside the sandbox it starts fine); `__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json` avoids it. With both it starts and creates `X99`; xkbcomp warnings are non-fatal |
| P2 | `flutter test --no-pub -d linux --reporter json <file>` of a scratch `flutter create --offline` app builds and runs there with `DISPLAY`, `GDK_BACKEND=x11`, `NO_AT_BRIDGE=1` (VM service over loopback, no D-Bus, software GL) | 03-04 | yes: builds and runs both cases in ~10 s; the app itself needs no EGL override |
| P3 | the json output names each `testWidgets` case exactly, and its non-JSON lines don't start with `{` | 03-04 | yes: cases are named exactly; the only non-JSON lines are `Building Linux application...` and `✓ Built …`. A failed `expect` is `result: "error"` with `isFailure: false`, never `"failure"` |
| P4 | a scratch app depending on `sqlite3` with the root `hooks: user_defines: sqlite3: source: sqlite3mc` builds offline from a seeded `.dart_tool/hooks_runner/shared/` | 05-03, 05-05 | yes, only from a cache holding this sqlite3 version's `libsqlite3mc` download: the main checkout's cache had only stale `libsqlite3.so` downloads, which `seedNativeAssets`' any-`download-*` check accepts, and the build then tried github.com offline. Pinned to the workspace's 3.9.1 (a fresh resolve took 3.9.2) |
| P5 | with `bin/cache/artifacts/engine/linux-x64` present the build needs no network; without it the build fails offline | 05-03 | yes: present → offline build; with `linux-x64` moved aside (in the SDK overlay) flutter re-downloads the cache from `sky_engine.zip` and fails on the host lookup |
| P6 | Xvfb started inside the Claude agent sandbox fails (expected), and how (`agentctl t` message wording) | 03-08 | yes, it fails, silently: `/tmp` is read-only and seccomp denies `socket(AF_UNIX)` (EPERM), so Xvfb stays alive with no output, no lock and no `X99` socket. `agentctl t` must detect it by the socket not appearing within a timeout, e.g. "no X display socket appeared — device tests need the gate sandbox" |
| P7 | cold build time of `apps/smriti` with `flutter build linux --debug` on this machine (sizes `device_file_minutes`) | 03-01 | 45.9 s wall (1m04 user) for a cold `flutter build linux --debug` of `apps/smriti` |
| P8 | `--timeout 5m` is honoured per case in a `-d linux` run | 03-04 | **no**: with `--timeout 15s` a 40 s case passed after 43 s. A per-test `timeout: Timeout(...)` is honoured: the case errors with `TimeoutException after 0:00:15` and the next case still runs |
| P9 | a device run leaves tracked files (`apps/smriti/linux/flutter/generated_*`) unchanged | 03-04 | yes: `integration_test` has no Linux plugin, so it isn't in `generated_plugins.cmake`/the registrant, and the cold `apps/smriti` build left every tracked file unchanged |
| P10 | A20 smoke: the compiled agentctl's `t` on a scratch `integration_test/smoke_test.dart` (one passing, one failing case) through `run.sh`, network off, no host display | 06-02 | yes: `AGENT_SDK=<flutter root> bash tool/agentctl/sandbox/run.sh .agent/probe/agentctl t apps/probe_app/integration_test/smoke_test.dart` took 7.0 s wall (build included), exit 1, `{"gate":"t","ok":false,"summary":"1 passed, 1 failed",...,"failing":["apps/probe_app/integration_test/smoke_test.dart: failing case ..."]}`; reproduced with the same result. `t` names only failing cases, so the passing one is counted in `passed`, not named |

Re-planned after the probe:

- P1 → [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20]]: the display creates `/tmp/.X11-unix` and pins Mesa's EGL vendor (03-02); `stop` moved to a new 03-03 ([[specs/agentctl_integration_test/notes/d22_probe_replan|D22]]).
- P3: `TestRun.parse` already counts `result: "error"` as failing; A7 and 03-04's fixture use the device's shape.
- P6: the socket timeout already catches the silent agent-sandbox failure; its cause wording is in the [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] note.
- P7 and P8 → [[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]: no `--timeout`, a per-test `timeout:` of 5 minutes; `device_file_minutes` 30 and `device_gate_minutes` 75 ([[specs/agentctl_integration_test/notes/d7_device_budgets|D7]]).
- P4 → [[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21]]: the seed requires the locked sqlite3mc download (new 05-05).

## Decisions

[[specs/agentctl_integration_test/notes/d4_probe_and_smoke|D4]], [[specs/agentctl_integration_test/notes/d19_case_timeout|D19]], [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20]], [[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21]], [[specs/agentctl_integration_test/notes/d22_probe_replan|D22]]
