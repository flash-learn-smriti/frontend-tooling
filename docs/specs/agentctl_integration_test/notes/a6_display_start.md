---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A6
---
# A6 · The display picks a free number and fails clearly

Given `/tmp/.X11-unix/X99` exists and `X100` doesn't, when the display starts, then it launches `Xvfb :100 -screen 0 1920x1080x24 -nolisten tcp` and returns once `/tmp/.X11-unix/X100` exists, with `env` `{DISPLAY: :100, GDK_BACKEND: x11, NO_AT_BRIDGE: 1}`. Given `/tmp/.X11-unix` is missing, then it is created with mode 1777 before Xvfb launches. Given `/usr/share/glvnd/egl_vendor.d/50_mesa.json` exists, then Xvfb's env holds `__EGL_VENDOR_LIBRARY_FILENAMES` set to that path; given it doesn't, the variable is not set. Given `/tmp/.X11-unix` can't be created, `Xvfb` cannot be launched, or the socket hasn't appeared after 10 s, then start throws `DisplayUnavailable` whose message names `Xvfb` and `mise run doctor`, the launched process (if any) is killed, and no `flutter` command runs.

## Decisions

[[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]], [[specs/agentctl_integration_test/notes/d13_device_env|D13]], [[specs/agentctl_integration_test/notes/d14_display_halts|D14]], [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20]]
