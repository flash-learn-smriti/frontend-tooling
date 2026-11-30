---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D13
---
# D13 · Device run environment and Xvfb arguments

Xvfb runs as `Xvfb :<n> -screen 0 1920x1080x24 -nolisten tcp`, `<n>` the first number from 99 with no `/tmp/.X11-unix/X<n>`; start waits up to 10 s for that socket. The device command's env adds `DISPLAY=:<n>`, `GDK_BACKEND=x11` and `NO_AT_BRIDGE=1` to `gateTestEnv`. Stop sends SIGTERM, then SIGKILL when Xvfb hasn't exited within 2 s, after a timed-out command too. (user: no objection) The socket directory and the EGL vendor pin the probe found necessary are [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20]].
