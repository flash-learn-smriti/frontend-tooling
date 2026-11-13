---
id: 03-01
title: "LockStore, IoLockStore and LockRecord"
packages: [tool/agentctl]
tdd: strict
decisions: [D9, D20, D22, D28]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/lock_store.dart
  - tool/agentctl/lib/src/workspace/domain/entities/lock_record.dart
  - tool/agentctl/lib/src/workspace/data/io_lock_store.dart
stubs: |
  // tool/agentctl/lib/src/workspace/domain/entities/lock_record.dart — freezed
  @Freezed(fromJson: false, toJson: false) abstract class LockRecord with _$LockRecord {
    const LockRecord._();
    const factory LockRecord({required int pid, required DateTime started}) = _LockRecord;
    Map<String, Object?> toJson() => throw UnimplementedError('tdd-stub');
  }
  // tool/agentctl/lib/src/workspace/domain/lock_store.dart
  abstract interface class HeldLock { String get path; void release(); }
  abstract interface class LockStore { Either<Failure, HeldLock> acquire(String path, LockRecord record); }
  // tool/agentctl/lib/src/workspace/data/io_lock_store.dart
  @LazySingleton(as: LockStore)
  class IoLockStore implements LockStore {
    const IoLockStore();
    @override Either<Failure, HeldLock> acquire(String path, LockRecord record) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/io_lock_store_test.dart
    cases:
      - "LockRecord.toJson encodes pid then started as UTC ISO (A6)"
      - "acquire creates the parents and writes the record compact with no newline (A9)"
      - "acquire while another process holds the file is Left(Failure.gate) naming the path and the holder's pid (A9)"
      - "acquire of a file whose content is not JSON reports pid unknown when held (A9)"
      - "after release another acquire in a subprocess succeeds (A9)"
      - "the container resolves LockStore to an IoLockStore (A16)"
passes_at_red: ["the container resolves LockStore to an IoLockStore (A16)"]
exemplar: tool/agentctl/test/lock_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/io_lock_store_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(']
commit: "feat(agentctl): LockStore, IoLockStore and LockRecord"
---
# 03-01 · LockStore, IoLockStore and LockRecord

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/lock_store|LockStore]] · [[specs/agentctl_filesys/notes/lock_record|LockRecord]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

fcntl locking has its own port and the lock file's content is an entity written byte for byte as today (A6, A9, A16).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.56.0` → `0.57.0` (first step of this chain; no later step of the chain bumps it).
- The three files of `stubs:`; the generated freezed part of `lock_record.dart` is committed; the annotation on `IoLockStore` is written at red.
- `IoLockStore.acquire` is today's `RunLock.acquire` body with the record passed in: parent created, `openSync(mode: FileMode.append)`, `lockSync(FileLock.exclusive)`; on `FileSystemException` close the handle and return `Left(Failure.gate('another chain run holds $path (pid ${holder})'))` with `holder` from the file's `pid` or `unknown`; else `truncateSync(0)`, `writeStringSync(jsonEncode(record.toJson()))`, `flushSync()`, `Right(_HeldFile(path, raf))` whose `release` is `closeSync`.
- The held-by-another-process cases reuse `test/_hold_lock.dart` as `lock_test.dart` does (a `_Holder` helper copied into the test).
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after writing the annotations, before your self-check.

## Don't

- Don't change `RunLock` yet (03-02).
- Don't let the holder read its own file or take a second lock in-process: fcntl locks belong to the process (today's comment in `locks.dart` explains).
