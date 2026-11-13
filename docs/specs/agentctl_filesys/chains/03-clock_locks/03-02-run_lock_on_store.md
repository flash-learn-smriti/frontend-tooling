---
id: 03-02
title: "RunLock on the lock store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D9, D18]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/locks.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/lock_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(', 'RandomAccessFile', '\bFile\(', 'FileLock']
commit: "refactor(agentctl): RunLock on LockStore and Clock"
---
# 03-02 · RunLock on the lock store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/run_lock|RunLock]] · [[specs/agentctl_filesys/notes/lock_store|LockStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`RunLock` keeps its API and error text but holds a `HeldLock`; `locks.dart` has no `dart:io` file API and no `DateTime.now()`.

## Do

- `static RunLock acquire(String path, {LockStore locks = const IoLockStore(), Clock clock = const SystemClock()})`: builds `LockRecord(pid: io.pid, started: clock.now())`, `locks.acquire(path, record).orThrow()` (the folded `Failure.gate` is today's `GateError` text), keeps the `HeldLock`; `release()` delegates; `acquireAll(paths, {locks, clock})` passes both through.
- Delete `_holder` and the `RandomAccessFile` field; `import 'dart:io' show pid` only.
- `test/lock_test.dart` keeps every case; a case that checks `started.isUtc` may pass a `FakeClock` (setup only).

## Don't

- Don't change the error text or the all-or-none semantics of `acquireAll`.
