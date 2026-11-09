---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D9
---
# D9 · Locks

A separate [[specs/agentctl_filesys/notes/lock_store|LockStore]] port (`acquire(path, LockRecord) → Either<Failure, HeldLock>`), `IoLockStore` in `workspace/data/`; `RunLock` keeps its API over it. fcntl locking cannot be a `FileStore` method. *(planner, no objection)*
