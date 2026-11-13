---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# LockRecord

The content of `run.lock` and `machine.lock`: the holder's pid and start time.

Where it lives: `tool/agentctl/lib/src/workspace/domain/entities/lock_record.dart`, freezed.

## Facts

- `toJson()` → `{'pid': pid, 'started': started.toUtc().toIso8601String()}`; written by
  [[specs/agentctl_filesys/notes/lock_store|LockStore]] compact, no trailing newline.
- `started` comes from the `Clock` of `RunLock.acquire` (D18).

## Decisions

D9, D18.
