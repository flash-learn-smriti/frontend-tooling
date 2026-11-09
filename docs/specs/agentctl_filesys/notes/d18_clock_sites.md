---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D18
---
# D18 · Clock sites

`Ledger`, `readJson`, `RunLock` (which stamps the `LockRecord`), `entry.dart`'s status callback, `agentctl.dart` (`now`, `status`), `tracking`, `feature` (publish-plan dates) and `deps.markResolved` take `Clock clock = const SystemClock()`; tests pass a `FakeClock`. *(planner, no objection)*
