---
tags:
  - spec-note
topic: agentctl_filesys
kind: term
---
# RandomAccessFile

`dart:io`'s open file handle: what `locks.dart` holds today for `lockSync(FileLock.exclusive)`,
`truncateSync`, `writeStringSync` and `flushSync`.

## Facts

- The one `dart:io` type the [[specs/agentctl_filesys/notes/file_store|FileStore]] cannot wrap
  as a method (the lock lives with the open handle), hence the
  [[specs/agentctl_filesys/notes/lock_store|LockStore]] port; after 03-02 it appears only in
  `workspace/data/io_lock_store.dart`.

## Decisions

D9.
