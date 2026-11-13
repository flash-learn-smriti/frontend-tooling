---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A9
---
# A9 · Given SystemClock

Given `SystemClock`, when `now()` is read and `sleep(d)` awaited, then `now()` lies between two `DateTime.now()` reads around it and `sleep` waits at least `d`; `FakeClock` advances `now()` by every `sleep` and records the durations.
