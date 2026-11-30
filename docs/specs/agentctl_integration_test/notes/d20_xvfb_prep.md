---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D20
---
# D20 · XvfbDisplay prepares the socket dir and pins Mesa's EGL vendor

Inside `run.sh` Xvfb starts only when `/tmp/.X11-unix` exists with mode 1777 and, on a host with `nvidia-utils`, when glvnd is pointed at Mesa ([[specs/agentctl_integration_test/notes/probe_findings|P1]]). The [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] does both itself: it creates the directory when it is missing, and sets `__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json` in Xvfb's own env only when that file exists. A directory it can't create is a `DisplayUnavailable`. `run.sh` stays display-free ([[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]]). (user)

## Decisions

[[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]], [[specs/agentctl_integration_test/notes/d13_device_env|D13]]
