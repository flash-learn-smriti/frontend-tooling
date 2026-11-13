---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# LockStore

The fcntl-lock seam: take an exclusive OS lock on a file and write the holder's record
through the locked handle.

Where it lives: `tool/agentctl/lib/src/workspace/domain/lock_store.dart` —
`abstract interface class LockStore { Either<Failure, HeldLock> acquire(String path, LockRecord record); }`
and `abstract interface class HeldLock { String get path; void release(); }`;
`IoLockStore` (`const`, `@LazySingleton(as: LockStore)`) in
`tool/agentctl/lib/src/workspace/data/io_lock_store.dart`;
`LockRecord` in `tool/agentctl/lib/src/workspace/domain/entities/lock_record.dart`.

## Facts

- `LockRecord` is freezed: `const factory LockRecord({required int pid, required DateTime started})`;
  `toJson()` is `{'pid': pid, 'started': started.toUtc().toIso8601String()}` — today's
  `locks.dart` map, written compact with no newline.
- `IoLockStore.acquire`: parent dir created, `openSync(mode: FileMode.append)`,
  `lockSync(FileLock.exclusive)`; on `FileSystemException` the handle is closed and the
  result is `Left(Failure.gate('another chain run holds $path (pid ${holder})'))`, `holder`
  read from the file's `pid` or `unknown`; else `truncateSync(0)`, write the record, `flushSync`,
  `Right(HeldLock)`. `release` closes the handle. The holder never reads its own file.
- `RunLock` keeps `acquire(path)`, `acquireAll(paths)` and `release()` over it; its
  `GateError` text is the folded `Failure.gate`.

## Decisions

D9.
