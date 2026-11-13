---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# IoLockStore

The `dart:io` adapter of [[specs/agentctl_filesys/notes/lock_store|LockStore]]: today's
`RunLock.acquire` body with the record passed in.

Where it lives: `tool/agentctl/lib/src/workspace/data/io_lock_store.dart`, `const`,
`@LazySingleton(as: LockStore)`.

## Facts

- Returns `Left(Failure.gate('another chain run holds $path (pid $holder)'))` when the fcntl
  lock is taken elsewhere; `Right(HeldLock)` otherwise, the record written through the locked
  handle, compact, no newline.
- Not in `constructedOnlyInData`: `RunLock` defaults to `const IoLockStore()` (D6).

## Decisions

D9.
