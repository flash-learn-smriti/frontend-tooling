---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# RunLock

An exclusive OS lock on `run.lock` (per topic) or `machine.lock`, held until `release` or the
process dies.

Where it lives: `tool/agentctl/lib/src/orchestrator/locks.dart`.

## Facts

- `RunLock.acquire(path)` throws `GateError('another chain run holds $path (pid $n)')` when
  held elsewhere; `acquireAll(paths)` takes all or none; `release()`.
- After 03-02 it is a thin wrapper: `acquire(path, {LockStore locks = const IoLockStore(), Clock clock = const SystemClock()})`
  builds a `LockRecord(pid: io.pid, started: clock.now())`, calls `locks.acquire(path, record).orThrow()`
  and keeps the `HeldLock`; `release` delegates.
- Tested by `test/lock_test.dart` with a subprocess holder (`test/_hold_lock.dart`).

## Decisions

D9, D18.
