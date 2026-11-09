---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A10
---
# A10 · Given a process group started with

Given a process group started with `setsid`, when `ProcessControl.killGroup(pid)` runs, then no member is left and `isAlive(pid)` is false; `isAlive` of this process is true; `userId()` equals `id -u`.
